ADS_WorkshopState = ADS_WorkshopState or {}

local M = ADS_WorkshopState

-- ==========================================================
--                      WORKSHOP STATE
-- ==========================================================
--
-- Mission level state of the workshops: everything the workshop types need
-- that is not vehicle state (own workshop upgrades and staff, dealer
-- warranty contracts and season queues, mobile service pricing). Each state
-- module owns one concern and one scope:
--
--     global  - one record ("global"), e.g. a dealer queue
--     farm    - one record per farmId, e.g. own workshop upgrades
--     vehicle - one record per server vehicle uniqueId (M.getVehicleKey),
--               e.g. a warranty contract
--     site    - one record per stable workshop building key, e.g. type override
--
-- The data of a module is plain data only: nested tables with string keys or
-- positive integer array keys and number / string / boolean values. Functions,
-- userdata and references to game objects are rejected by the validator, so one shared
-- serializer covers the savegame file and the network stream and modules
-- never write their own serialization:
--
--     ADS_WorkshopState.registerModule("ownWorkshop", {
--         scope = "farm",
--         version = 1,
--         createDefault = function(scopeKey) return {staffLevel = 0} end,
--         onChanged = function(scopeKey, data)
--             -- runs on the server and on every client
--         end
--     })
--
-- Mutations run on the server and replicate to clients unless the module
-- is serverOnly (e.g. pending stock returns). The returned tables are shared
-- state and must never be mutated by a reader:
--
--     local data = ADS_WorkshopState.get("ownWorkshop", farmId)
--     ADS_WorkshopState.update("ownWorkshop", farmId, function(data)
--         data.staffLevel = data.staffLevel + 1
--     end)
--
-- Modifier providers must read state through the context, so a client and
-- the server resolve the same quotes:
--
--     ADS_Workshop.registerModifierProvider("ownWorkshopUpgrades", function(ctx)
--         local upgrades = ctx.getState("ownWorkshop")     -- or
--         -- ADS_WorkshopState.getForContext(ctx, "ownWorkshop")
--         local staffLevel = upgrades ~= nil and upgrades.staffLevel or 0
--         if staffLevel <= 0 then
--             return {}
--         end
--         return {{id = "ownWorkshopStaff", source = "ownWorkshop", priority = 10, effects = {
--             {param = "laborRatePerHour", op = "mul", value = 1 - staffLevel * 0.05},
--             {param = "durationMultiplier", op = "mul", value = 1 - staffLevel * 0.05}
--         }}}
--     end)
--
-- Player actions (hiring staff, changing a salary) are client requests that
-- the server validates and applies. A pending farm record precedes the
-- result for partner toggles, stale training quotes and blocked cancellations so their
-- controls can refresh immediately. The reason codes of the result are shown
-- through the ads_ws_error_<reason> translation keys:
--
--     ADS_WorkshopState.registerAction("hireStaff", {
--         permission = "farmManager",
--         validate = function(context, payload)
--             local upgrades = ADS_WorkshopState.get("ownWorkshop", context.farmId)
--             if (upgrades.staffLevel or 0) >= 3 then
--                 return false, "staffLimitReached"
--             end
--             return true
--         end,
--         apply = function(context, payload)
--             return ADS_WorkshopState.update("ownWorkshop", context.farmId, function(data)
--                 data.staffLevel = (data.staffLevel or 0) + (payload.count or 1)
--             end)
--         end
--     })
--
--     ADS_WorkshopState.requestAction("hireStaff", {count = 1},
--         {vehicle = vehicle}, function(ok, reason)
--             if not ok then
--                 InfoDialog.show(ADS_WorkshopState.getErrorMessage(reason))
--             end
--         end)
--
-- Trusted server systems use executeServerAction instead. It still runs the
-- action validator, but has no player identity and does not apply player
-- permission rules:
--
--     ADS_WorkshopState.executeServerAction("hireStaff", {count = 1},
--         {farmId = farmId})
--     ADS_WorkshopState.unregisterAction("hireStaff")
--
-- Money leaves the farm account through ADS_Workshop.changeFarmBalance; a
-- daily cost cycle listens to the time events of ADS_Workshop.EVENTS:
--
--     ADS_Workshop.addListener(ADS_Workshop.EVENTS.DAY_CHANGED, function(timeInfo)
--         for _, farmId in ipairs(getFarmIdsWithStaff()) do
--             ADS_Workshop.changeFarmBalance(farmId, -getWages(farmId))
--         end
--     end)
--
-- Progress rules and quote adjusters read state the same way. A dealer queue
-- gates the progress of a work order and a warranty discount adds a price
-- line that reaches the bill and the service log:
--
--     ADS_Workshop.registerProgressRule("dealerQueue", {priority = 20,
--         check = function(ctx, vehicle, workOrder, options)
--             local queue = ADS_WorkshopState.getForContext(ctx, "dealerQueue")
--             if not isNextInQueue(queue, vehicle) then
--                 return false, "workshopQueueFull"
--             end
--             return true
--         end})
--
--     ADS_Workshop.registerQuoteAdjuster("warranty", {priority = 10,
--         adjust = function(ctx, vehicle, procedure, quote)
--             local warranty = ADS_WorkshopState.getForContext(ctx, "warranty")
--             if warranty ~= nil and warranty.covers == procedure.type then
--                 return {{id = "warranty", labelKey = "ads_ws_warranty_discount",
--                     kind = "discount", amount = -quote.price}}
--             end
--             return {}
--         end})
--
-- Persistence lives in <savegameDirectory>/ads_workshops.xml: the format
-- version and one record per module + scope key, carrying the module version
-- for migrations. Records of unregistered modules (a disabled mod) survive
-- load and save untouched. The in-memory store belongs to one mission.
-- A module registered with persistent = false is synchronized normally but
-- never saved or restored: its owner rebuilds the data for each mission.
--
-- One record accepts at most 4096 data nodes, strings up to 256 bytes and a
-- 60000-byte encoded payload. The payload limit stays below the FS25
-- streamWriteString limit. Data that grows with the number of vehicles
-- belongs in the vehicle scope; global state should contain only a summary.

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.SCOPES = {
    GLOBAL = "global",
    FARM = "farm",
    VEHICLE = "vehicle",
    SITE = "site"
}

local STATE_FILE_NAME = "ads_workshops.xml"
local STATE_FILE_ROOT = "adsWorkshops"
local STATE_FILE_VERSION = 1

-- Limits of the shared data codec and the validator. They keep a broken or
-- hostile module from flooding the savegame and the network stream.
local MAX_DATA_DEPTH = 6
local MAX_DATA_NODES = 4096
local MAX_STRING_LENGTH = 256
local MAX_PAYLOAD_LENGTH = 60000

-- ==========================================================
--                     SIMPLE DATA CODEC
-- ==========================================================

-- One tagged, length-prefixed token stream for both the savegame and the
-- network:  b0 / b1          boolean
--           n<number>;       number
--           s<length>:bytes  string
--           m<count>:        table with count (key, value) pairs; a key is a
--                            number or a string token
-- Table keys are written in a deterministic order, so equal data always
-- produces an equal payload.

local function encodeDataValue(value, output)
    local valueType = type(value)
    if valueType == "boolean" then
        output[#output + 1] = value and "b1" or "b0"
    elseif valueType == "number" then
        output[#output + 1] = "n" .. string.format("%.17g", value) .. ";"
    elseif valueType == "string" then
        output[#output + 1] = "s" .. string.format("%d:", #value) .. value
    else
        local keys = {}
        for key in pairs(value) do
            keys[#keys + 1] = key
        end
        table.sort(keys, function(first, second)
            if type(first) == type(second) then
                return first < second
            end
            return tostring(first) < tostring(second)
        end)
        local entries = {}
        for _, key in ipairs(keys) do
            encodeDataValue(key, entries)
            encodeDataValue(value[key], entries)
        end
        output[#output + 1] = "m" .. string.format("%d:", #keys)
        output[#output + 1] = table.concat(entries)
    end
end

local function decodeDataValue(payload, cursor, depth, state)
    if depth > MAX_DATA_DEPTH then
        state.reason = "stateDataTooDeep"
        return nil
    end
    state.nodes = state.nodes + 1
    if state.nodes > MAX_DATA_NODES then
        state.reason = "stateDataTooLarge"
        return nil
    end
    local tag = string.sub(payload, cursor, cursor)
    if tag == "b" then
        local flag = string.sub(payload, cursor + 1, cursor + 1)
        if flag ~= "0" and flag ~= "1" then
            return nil
        end
        return flag == "1", cursor + 2
    elseif tag == "n" then
        local separator = string.find(payload, ";", cursor + 1, true)
        if separator == nil then
            return nil
        end
        local value = tonumber(string.sub(payload, cursor + 1, separator - 1))
        if value == nil then
            return nil
        end
        return value, separator + 1
    elseif tag == "s" then
        local separator = string.find(payload, ":", cursor + 1, true)
        local length = separator ~= nil
            and tonumber(string.sub(payload, cursor + 1, separator - 1)) or nil
        if length == nil or length < 0 or length % 1 ~= 0
            or length > MAX_STRING_LENGTH
            or separator + length > #payload then
            state.reason = "stateDataInvalid"
            return nil
        end
        return string.sub(payload, separator + 1, separator + length),
            separator + length + 1
    elseif tag == "m" then
        local separator = string.find(payload, ":", cursor + 1, true)
        local count = separator ~= nil
            and tonumber(string.sub(payload, cursor + 1, separator - 1)) or nil
        if count == nil or count < 0 or count % 1 ~= 0 then
            return nil
        end
        local result = {}
        local nextCursor = separator + 1
        for _ = 1, count do
            local key
            local value
            key, nextCursor = decodeDataValue(payload, nextCursor, depth + 1, state)
            local keyType = type(key)
            if key == nil or (keyType ~= "number" and keyType ~= "string")
                or (keyType == "number" and (key ~= key or key == math.huge
                    or key == -math.huge or key < 1 or key % 1 ~= 0))
                or (keyType == "string" and string.find(key, "%c") ~= nil)
                or result[key] ~= nil then
                return nil
            end
            value, nextCursor = decodeDataValue(payload, nextCursor, depth + 1, state)
            if value == nil or nextCursor == nil then
                return nil
            end
            result[key] = value
        end
        return result, nextCursor
    end
    return nil
end

local validateDataValue

local function validateDataKey(key, depth, state)
    if depth > MAX_DATA_DEPTH then
        return false, "stateDataTooDeep"
    end
    state.nodes = state.nodes + 1
    if state.nodes > MAX_DATA_NODES then
        return false, "stateDataTooLarge"
    end
    local keyType = type(key)
    if keyType == "string" then
        if #key > MAX_STRING_LENGTH or string.find(key, "%c") ~= nil then
            return false, "stateDataInvalid"
        end
        return true
    elseif keyType == "number" then
        if key ~= key or key == math.huge or key == -math.huge
            or key < 1 or key % 1 ~= 0 then
            return false, "stateDataInvalid"
        end
        return true
    end
    return false, "stateDataInvalid"
end

validateDataValue = function(value, depth, state)
    if depth > MAX_DATA_DEPTH then
        return false, "stateDataTooDeep"
    end
    state.nodes = state.nodes + 1
    if state.nodes > MAX_DATA_NODES then
        return false, "stateDataTooLarge"
    end
    local valueType = type(value)
    if valueType == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return false, "stateDataInvalid"
        end
        return true
    elseif valueType == "string" then
        if #value > MAX_STRING_LENGTH or string.find(value, "%c") ~= nil then
            return false, "stateDataInvalid"
        end
        return true
    elseif valueType == "boolean" then
        return true
    elseif valueType == "table" then
        -- Plain nested tables only: a metatable marks a game object, and
        -- functions, userdata and threads never survive the serialization.
        if getmetatable(value) ~= nil then
            return false, "stateDataInvalid"
        end
        for key, entry in pairs(value) do
            local ok, reason = validateDataKey(key, depth + 1, state)
            if not ok then
                return false, reason
            end
            ok, reason = validateDataValue(entry, depth + 1, state)
            if not ok then
                return false, reason
            end
        end
        return true
    end
    return false, "stateDataInvalid"
end

--- Serializes plain module data into the shared payload string, the same one
--- the savegame and the network stream carry. Never throws: functions,
--- userdata, cycles, non-string or non-integer keys and exceeded limits
--- return nil with a reason.
function M.serializeData(data)
    local valid, reason = M.validateData(data)
    if not valid then
        return nil, reason or "stateDataInvalid"
    end
    local output = {}
    local ok = pcall(encodeDataValue, data, output)
    if not ok then
        return nil, "stateDataInvalid"
    end
    local payload = table.concat(output)
    if #payload > MAX_PAYLOAD_LENGTH then
        return nil, "stateDataTooLarge"
    end
    return payload
end

--- Parses a payload written by serializeData and validates the complete
--- decoded table. Every savegame, synchronization and action input uses this
--- function, so codec limits and accepted data stay identical on all paths.
function M.decodeAndValidate(payload)
    if type(payload) ~= "string" or payload == "" then
        return nil, "stateDataInvalid"
    end
    if #payload > MAX_PAYLOAD_LENGTH then
        return nil, "stateDataTooLarge"
    end
    local state = {nodes = 0, reason = nil}
    local data, cursor = decodeDataValue(payload, 1, 1, state)
    if state.reason ~= nil then
        return nil, state.reason
    end
    if data == nil or cursor ~= #payload + 1 then
        return nil, "stateDataInvalid"
    end
    local valid, reason = M.validateData(data)
    if not valid then
        return nil, reason or "stateDataInvalid"
    end
    return data
end

--- Backwards-compatible public name for the shared decoder and validator.
function M.deserializeData(payload)
    return M.decodeAndValidate(payload)
end

--- Validates plain module data: types, depth and size. Returns ok, reason.
function M.validateData(data)
    if type(data) ~= "table" then
        return false, "stateDataInvalid"
    end
    return validateDataValue(data, 1, {nodes = 0})
end

-- ==========================================================
--                          HELPERS
-- ==========================================================

local stateModules = {}
local actions = {}
local store = {}
local pendingSync = {}
local nextRequestId = 0
local pendingActionCallbacks = {}

local function getIsServer()
    return g_currentMission ~= nil and g_currentMission.getIsServer ~= nil
        and g_currentMission:getIsServer() == true
end

-- Errors of state modules (broken defaults, failed migrations and mutations)
-- are reported here instead of being swallowed.
local function logError(message, ...)
    if Logging ~= nil and Logging.error ~= nil then
        Logging.error(message, ...)
    else
        print("Error: " .. string.format(message, ...))
    end
end

local function normalizeScopeKey(module, scopeKey)
    if module == nil or module.scope == M.SCOPES.GLOBAL then
        return "global"
    elseif module.scope == M.SCOPES.FARM then
        return tostring(math.floor(tonumber(scopeKey) or 0))
    end
    return tostring(scopeKey or "")
end

local defaultWarnings = {}

local function createDefaultData(module, scopeKey)
    if module == nil or module.createDefault == nil then
        return {}
    end
    local ok, data = pcall(module.createDefault, scopeKey)
    if ok and type(data) == "table" then
        local payload = M.serializeData(data)
        if payload ~= nil then
            return data
        end
    end
    local warningKey = tostring(module.id) .. "|" .. tostring(scopeKey)
    if defaultWarnings[warningKey] == nil then
        defaultWarnings[warningKey] = true
        logError(
            "ADS_WorkshopState: createDefault of '%s' (%s) returned invalid data, using an empty record",
            tostring(module.id),
            tostring(scopeKey)
        )
    end
    return {}
end

local function getEntryPayload(moduleId, scopeKey, entry)
    if entry.payload ~= nil then
        return entry.payload
    end
    local payload, reason = M.serializeData(entry.data or {})
    if payload ~= nil then
        entry.payload = payload
        entry.savedPayload = payload
        return payload
    end
    logError(
        "ADS_WorkshopState: payload of '%s' (%s) could not be encoded: %s",
        tostring(moduleId),
        tostring(scopeKey),
        tostring(reason or "stateDataInvalid")
    )
    return entry.savedPayload
end

local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(first, second)
        return tostring(first) < tostring(second)
    end)
    return keys
end

local function deliverResult(callback, ok, reason)
    if type(callback) == "function" then
        callback(ok == true, reason)
    end
end

local function runOnChanged(module, scopeKey, data)
    if module == nil or module.onChanged == nil then
        return
    end
    local ok, err = pcall(module.onChanged, scopeKey, data)
    if not ok then
        logError(
            "ADS_WorkshopState: onChanged of '%s' (%s) failed: %s",
            tostring(module.id),
            tostring(scopeKey),
            tostring(err)
        )
    end
end

-- Data of an older module version moves forward here; a module without a
-- migrate hook accepts stored data as the current version. A failed or
-- invalid migration returns a reason instead of data: the caller keeps the
-- original payload untouched and the module falls back to its defaults, so a
-- broken migration can never destroy saved data.
local function migrateEntry(module, data, fromVersion)
    if module == nil then
        return data
    end
    if fromVersion == module.version or module.migrate == nil then
        return data
    end
    local ok, migrated = pcall(module.migrate, data, fromVersion)
    if not ok then
        return nil, "stateMigrationFailed"
    end
    if type(migrated) ~= "table" then
        return nil, "stateMigrationFailed"
    end
    local payload = M.serializeData(migrated)
    if payload == nil then
        return nil, "stateMigrationFailed"
    end
    return migrated, nil, payload
end

-- Applies one record of the store. keepRaw marks the savegame load path:
-- undecodable payloads and failed migrations are preserved there exactly as
-- loaded (written back like records of unregistered modules), while the
-- network path ignores such payloads with an error in the log. Records of
-- unregistered modules always keep their payload untouched.
local function applyEntry(moduleId, scope, scopeKey, version, payload, keepRaw)
    local module = stateModules[moduleId]
    local entry = {
        scope = scope,
        version = math.max(math.floor(tonumber(version) or 1), 1),
        data = nil,
        payload = nil,
        savedPayload = payload
    }

    local data, decodeReason = M.decodeAndValidate(payload)
    if data == nil then
        logError(
            "ADS_WorkshopState: invalid payload of '%s' (%s): %s",
            tostring(moduleId),
            tostring(scopeKey),
            tostring(decodeReason or "stateDataInvalid")
        )
        if not keepRaw then
            return nil
        end
        entry.payload = payload
    elseif module == nil then
        entry.data = data
        entry.payload = payload
    else
        local migrated, migrateReason, migratedPayload = migrateEntry(module, data, entry.version)
        if migrated == nil then
            logError(
                "ADS_WorkshopState: migration of '%s' (%s) failed: %s",
                tostring(moduleId),
                tostring(scopeKey),
                tostring(migrateReason or "stateMigrationFailed")
            )
            if not keepRaw then
                return nil
            end
            entry.payload = payload
        else
            entry.data = migrated
            entry.version = module.version
            entry.payload = migratedPayload
        end
    end

    local moduleStore = store[moduleId] or {}
    store[moduleId] = moduleStore
    moduleStore[scopeKey] = entry
    if module ~= nil and entry.data ~= nil then
        runOnChanged(module, scopeKey, entry.data)
    end
    return entry
end

local function getSyncKey(moduleId, scope, scopeKey)
    return moduleId .. "|" .. scope .. "|" .. scopeKey
end

local function queueSync(moduleId, entry, scopeKey)
    local payload = getEntryPayload(moduleId, scopeKey, entry)
    if payload == nil then
        return
    end
    pendingSync[getSyncKey(moduleId, entry.scope, scopeKey)] = {
        moduleId = moduleId,
        scope = entry.scope,
        key = scopeKey,
        version = entry.version,
        payload = payload
    }
end

-- ==========================================================
--                      MODULE REGISTRY
-- ==========================================================

--- Registers a state module: a mission level store of plain data in one of
--- the scopes "global", "farm" (farmId), "vehicle" (vehicle.uniqueId) or
--- "site" (ADS_Workshop.getSiteKey of a workshop building).
--- createDefault(scopeKey) seeds an empty scope; migrate(data, fromVersion)
--- moves old records forward; onChanged(scopeKey, data) runs after every
--- change on the server and on the clients; shouldKeep(scopeKey, data) can
--- keep records the default pruning would drop at save time.
--- persistent = false excludes a derived snapshot from save/load only.
--- serverOnly = true keeps pending server operations out of both sync paths.
function M.registerModule(id, definition)
    definition = type(definition) == "table" and definition or {}
    if id == nil then
        return nil, "missingStateModuleId"
    end
    local scope = definition.scope
    if scope ~= M.SCOPES.GLOBAL and scope ~= M.SCOPES.FARM
        and scope ~= M.SCOPES.VEHICLE and scope ~= M.SCOPES.SITE then
        scope = M.SCOPES.GLOBAL
    end
    stateModules[id] = {
        id = id,
        scope = scope,
        version = math.max(math.floor(tonumber(definition.version) or 1), 1),
        createDefault = definition.createDefault,
        migrate = definition.migrate,
        onChanged = definition.onChanged,
        persistent = definition.persistent ~= false,
        serverOnly = definition.serverOnly == true,
        shouldKeep = definition.shouldKeep
    }
    return stateModules[id]
end

--- All registered state modules, ordered by id, for debug output.
function M.getModules()
    local result = {}
    for _, module in pairs(stateModules) do
        result[#result + 1] = module
    end
    table.sort(result, function(first, second)
        return first.id < second.id
    end)
    return result
end

function M.getModule(id)
    return stateModules[id]
end

-- ==========================================================
--                        DATA ACCESS
-- ==========================================================

--- Network-stable key of a vehicle for the "vehicle" scope. FS25 does not
--- stream Vehicle.uniqueId: a client generates its own local id in
--- VehicleSystem:addVehicle, so records keyed by the server id never match
--- it there. The server id travels in the ADS vehicle stream
--- (spec.serverUniqueId); on the server it is the vehicle's own uniqueId.
--- Every read that can run on a client (quotes, rules, badges, the workshop
--- window) uses this key; server-only writes get the same value either way.
function M.getVehicleKey(vehicle)
    if vehicle == nil then
        return nil
    end
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    if spec ~= nil and spec.serverUniqueId ~= nil then
        return spec.serverUniqueId
    end
    return vehicle.uniqueId
end

--- Module data for one scope key ("global" ignores the key). Works on the
--- server and on the clients; the returned table is shared state and must
--- never be mutated (use M.update on the server).
function M.get(moduleId, scopeKey)
    local module = stateModules[moduleId]
    if module == nil then
        return nil
    end
    local key = normalizeScopeKey(module, scopeKey)
    local entry = store[moduleId] ~= nil and store[moduleId][key] or nil
    if entry ~= nil and entry.data ~= nil then
        return entry.data
    end
    return createDefaultData(module, key)
end

--- Stored data of one scope key, or nil when nothing was stored. Unlike M.get
--- it never builds the default record, so frequent scans stay free of garbage.
--- The returned table is shared state and must never be mutated.
function M.peek(moduleId, scopeKey)
    local module = stateModules[moduleId]
    if module == nil then
        return nil
    end
    local entries = store[moduleId]
    local entry = entries ~= nil and entries[normalizeScopeKey(module, scopeKey)] or nil
    return entry ~= nil and entry.data or nil
end

--- Module data for the scope of the module, resolved from a workshop
--- context: "farm" reads the farm of the context vehicle, "vehicle" that
--- vehicle and "global" the single global record. Modifier providers and
--- rules read state only this way, never through globals.
function M.getForContext(ctx, moduleId)
    local module = stateModules[moduleId]
    if module == nil or ctx == nil then
        return nil
    end
    if module.scope == M.SCOPES.VEHICLE then
        return M.get(moduleId, M.getVehicleKey(ctx.vehicle))
    elseif module.scope == M.SCOPES.FARM then
        return M.get(moduleId, ctx.farmId)
    elseif module.scope == M.SCOPES.SITE then
        local placeable = ctx.vehicle ~= nil and ADS_Workshop.getWorkshopSite(ctx.vehicle) or nil
        return M.get(moduleId, ADS_Workshop.getSiteKey(placeable))
    end
    return M.get(moduleId, "global")
end

--- Changes module data. Server only: mutate(data) edits the stored table,
--- the result is encoded and rolled back when it is invalid, onChanged
--- runs, the workshop context revision grows and the clients are
--- synchronized. Returns ok, reason.
function M.update(moduleId, scopeKey, mutate)
    if type(mutate) ~= "function" then
        return false, "invalidStateUpdate"
    end
    if not getIsServer() then
        return false, "serverOnly"
    end
    local module = stateModules[moduleId]
    if module == nil then
        return false, "unknownStateModule"
    end
    local key = normalizeScopeKey(module, scopeKey)
    local moduleStore = store[moduleId] or {}
    store[moduleId] = moduleStore
    local entry = moduleStore[key]
    if entry == nil then
        entry = {
            scope = module.scope,
            version = module.version,
            data = createDefaultData(module, key)
        }
        moduleStore[key] = entry
    elseif entry.data == nil then
        entry.data = createDefaultData(module, key)
    end

    local snapshot = ADS_Utils.deepCopy(entry.data)
    local mutateOk, mutateError = pcall(mutate, entry.data)
    if not mutateOk then
        entry.data = snapshot
        logError(
            "ADS_WorkshopState: mutation of '%s' (%s) failed: %s",
            tostring(moduleId),
            tostring(key),
            tostring(mutateError)
        )
        return false, "stateMutationFailed"
    end
    local payload, reason = M.serializeData(entry.data)
    if payload == nil then
        entry.data = snapshot
        logError(
            "ADS_WorkshopState: mutation of '%s' (%s) produced invalid data: %s",
            tostring(moduleId),
            tostring(key),
            tostring(reason or "stateDataInvalid")
        )
        return false, reason or "stateDataInvalid"
    end

    entry.payload = payload
    entry.savedPayload = payload
    entry.version = module.version
    runOnChanged(module, key, entry.data)
    ADS_Workshop.invalidateContexts()
    if not module.serverOnly then queueSync(moduleId, entry, key) end
    return true
end

-- ==========================================================
--                        SYNCHRONIZATION
-- ==========================================================

local function broadcastSync(record)
    g_server:broadcastEvent(ADS_WorkshopStateSyncEvent.new(
        record.moduleId,
        record.scope,
        record.key,
        record.version,
        record.payload
    ), nil, nil, nil)
end

--- Sends the state changes collected since the last flush, one event per
--- changed module + scope + key. Called once per frame from ADS_Main:update,
--- so several changes of one frame travel as one batch.
function M.flushPendingSync()
    if next(pendingSync) == nil then
        return
    end
    local records = pendingSync
    pendingSync = {}
    if g_server == nil or not getIsServer() then
        return
    end
    for _, key in ipairs(sortedKeys(records)) do
        broadcastSync(records[key])
    end
end

--- Discards mission data and unanswered requests when leaving a session.
function M.reset()
    store = {}
    pendingSync = {}
    nextRequestId = 0
    pendingActionCallbacks = {}
    ADS_Workshop.invalidateContexts()
end

--- Applies one synchronized record on a client: the local record is replaced,
--- onChanged runs and the cached workshop contexts are dropped. Invalid
--- payloads are ignored with an error in the log.
function M.applySync(moduleId, scope, scopeKey, version, payload)
    if applyEntry(moduleId, scope, scopeKey, version, payload, false) == nil then
        return false
    end
    ADS_Workshop.invalidateContexts()
    return true
end

--- Sends every replicated record to one connecting client.
function M.synchronize(connection)
    if connection == nil or not getIsServer() then
        return
    end
    for _, moduleId in ipairs(sortedKeys(store)) do
        local moduleStore = store[moduleId]
        for _, key in ipairs(sortedKeys(moduleStore)) do
            local entry = moduleStore[key]
            local module = stateModules[moduleId]
            local payload = not (module and module.serverOnly) and getEntryPayload(moduleId, key, entry) or nil
            if payload ~= nil then
                connection:sendEvent(ADS_WorkshopStateSyncEvent.new(
                    moduleId,
                    entry.scope,
                    key,
                    entry.version,
                    payload
                ))
            end
        end
    end
end

-- ==========================================================
--                         PERSISTENCE
-- ==========================================================

local function getStateFilePath()
    local savegameFolderPath = g_currentMission.missionInfo.savegameDirectory
    if savegameFolderPath == nil then
        savegameFolderPath = ('%ssavegame%d'):format(
            getUserProfileAppPath(),
            g_currentMission.missionInfo.savegameIndex
        )
    end
    return savegameFolderPath .. "/" .. STATE_FILE_NAME
end

-- The unique ids of every vehicle currently in the mission. The vehicle list
-- lives in different places between game versions, so an empty scan keeps
-- every record instead of dropping state on a save.
local function getMissionVehicleIds()
    local ids = {}
    local count = 0
    local function addVehicle(vehicle)
        if type(vehicle) == "table" and vehicle.uniqueId ~= nil then
            local key = tostring(vehicle.uniqueId)
            if ids[key] == nil then
                ids[key] = true
                count = count + 1
            end
        end
    end
    if g_currentMission ~= nil then
        local vehicleSystem = g_currentMission.vehicleSystem
        if vehicleSystem ~= nil and vehicleSystem.getVehicles ~= nil then
            for _, vehicle in pairs(vehicleSystem:getVehicles() or {}) do
                addVehicle(vehicle)
            end
        end
        for _, vehicle in pairs(g_currentMission.vehicles or {}) do
            addVehicle(vehicle)
        end
    end
    if ADS_Main ~= nil then
        for _, vehicle in pairs(ADS_Main.vehicles or {}) do
            addVehicle(vehicle)
        end
    end
    return ids, count
end

-- Dead vehicle and farm records are dropped at save time; a module that
-- knows better keeps its records through shouldKeep(scopeKey, data).
local function getShouldKeepEntry(moduleId, entry, scopeKey, vehicleIds, vehicleCount)
    local module = stateModules[moduleId]
    if module ~= nil and module.shouldKeep ~= nil then
        local ok, keep = pcall(module.shouldKeep, scopeKey, entry.data)
        return ok and keep == true
    end
    if entry.scope == M.SCOPES.VEHICLE then
        return vehicleCount == 0 or vehicleIds[scopeKey] == true
    elseif entry.scope == M.SCOPES.FARM then
        return g_farmManager == nil or g_farmManager.getFarmById == nil
            or g_farmManager:getFarmById(tonumber(scopeKey)) ~= nil
    end
    return true
end

--- Writes every state record to <savegameDirectory>/ads_workshops.xml on the
--- server (hooked into FSBaseMission.saveSavegame like ADS_Config
--- .saveToXMLFile). Records of unregistered modules are written back as they
--- were loaded.
function M.saveToXMLFile()
    if g_currentMission == nil or not getIsServer()
        or g_currentMission.missionInfo == nil then
        return false
    end

    local vehicleIds, vehicleCount = getMissionVehicleIds()
    local xmlFile = XMLFile.create(
        "adsWorkshops",
        getStateFilePath(),
        STATE_FILE_ROOT
    )
    if xmlFile == nil then
        return false
    end
    xmlFile:setInt(STATE_FILE_ROOT .. "#version", STATE_FILE_VERSION)

    local moduleIndex = 0
    for _, moduleId in ipairs(sortedKeys(store)) do
        local moduleStore = store[moduleId]
        local moduleKey = string.format("%s.module(%d)", STATE_FILE_ROOT, moduleIndex)
        local entryIndex = 0
        local module = stateModules[moduleId]
        local keys = {}
        if module == nil or module.persistent then
            keys = sortedKeys(moduleStore)
        end
        for _, key in ipairs(keys) do
            local entry = moduleStore[key]
            if getShouldKeepEntry(moduleId, entry, key, vehicleIds, vehicleCount) then
                local entryKey = string.format("%s.entry(%d)", moduleKey, entryIndex)
                local payload = getEntryPayload(moduleId, key, entry)
                if payload ~= nil then
                    xmlFile:setString(entryKey .. "#key", tostring(key))
                    xmlFile:setString(entryKey .. "#scope", tostring(entry.scope or M.SCOPES.GLOBAL))
                    xmlFile:setInt(entryKey .. "#version", math.max(math.floor(tonumber(entry.version) or 1), 1))
                    xmlFile:setString(entryKey, payload)
                    entryIndex = entryIndex + 1
                end
            else
                moduleStore[key] = nil
            end
        end
        if entryIndex > 0 then
            xmlFile:setString(moduleKey .. "#id", tostring(moduleId))
            moduleIndex = moduleIndex + 1
        end
    end

    xmlFile:save()
    xmlFile:delete()
    return true
end

--- Loads the workshop state from <savegameDirectory>/ads_workshops.xml on the
--- server. Runs from the Mission00.loadMission00Finished hook (the same one
--- ADS_Config.loadFromXMLFile uses), so every record is in place before the
--- first update tick asks for a workshop context. A missing file means empty
--- state and old savegames load without errors.
function M.loadFromXMLFile()
    if g_currentMission == nil or not getIsServer()
        or g_currentMission.missionInfo == nil then
        return false
    end

    store = {}
    pendingSync = {}
    local path = getStateFilePath()
    if not fileExists(path) then
        return false
    end
    local xmlFile = XMLFile.loadIfExists("adsWorkshops", path)
    if xmlFile == nil then
        return false
    end

    local moduleIndex = 0
    while true do
        local moduleKey = string.format("%s.module(%d)", STATE_FILE_ROOT, moduleIndex)
        if not xmlFile:hasProperty(moduleKey) then
            break
        end
        local moduleId = xmlFile:getString(moduleKey .. "#id", "")
        local entryIndex = 0
        while true do
            local entryKey = string.format("%s.entry(%d)", moduleKey, entryIndex)
            if not xmlFile:hasProperty(entryKey) then
                break
            end
            local module = stateModules[moduleId]
            if module == nil or module.persistent then
                applyEntry(
                    moduleId,
                    xmlFile:getString(entryKey .. "#scope", M.SCOPES.GLOBAL),
                    xmlFile:getString(entryKey .. "#key", "global"),
                    xmlFile:getInt(entryKey .. "#version", 1),
                    xmlFile:getString(entryKey, ""),
                    true
                )
            end
            entryIndex = entryIndex + 1
        end
        moduleIndex = moduleIndex + 1
    end

    xmlFile:delete()
    ADS_Workshop.invalidateContexts()
    return true
end

-- ==========================================================
--                      PLAYER ACTIONS
-- ==========================================================

-- Sender and permission checks are identical on the local and the network
-- path (the rules of ADS_WorkOrderRequestEvent.canManageVehicle and the farm
-- manager probe of ADS_ConsoleCommandEvent): the sender is always a real
-- player and its farm is resolved from the player identity, never taken from
-- the request target.
local function getSenderIdentity(connection)
    if connection ~= nil and not connection:getIsServer() then
        local userId = g_currentMission.userManager:getUserIdByConnection(connection)
        local farm = g_farmManager:getFarmByUserId(userId)
        return userId, farm ~= nil and farm.farmId or nil, farm
    end
    -- Host and single player run as the current player of this machine.
    local userId = g_currentMission ~= nil and g_currentMission.playerUserId or nil
    local farmId = g_currentMission ~= nil and g_currentMission.getFarmId ~= nil
        and g_currentMission:getFarmId() or nil
    local farm = g_farmManager ~= nil and g_farmManager.getFarmById ~= nil
        and farmId ~= nil and g_farmManager:getFarmById(farmId) or nil
    return userId, farmId, farm
end

-- The FS25 farm role flag of the sender. A missing player entry falls back
-- only in a mission explicitly marked as single player. Multiplayer hosts
-- and dedicated servers therefore require isFarmManager just like clients.
local function getIsFarmManager(farm, userId)
    if farm == nil then
        return false
    end
    local ok, player = pcall(function()
        return farm.userIdToPlayer ~= nil and farm.userIdToPlayer[userId] or nil
    end)
    if not ok then
        return false
    end
    if player ~= nil and player.isFarmManager ~= nil then
        return player.isFarmManager == true
    end
    local dynamicInfo = g_currentMission ~= nil
        and g_currentMission.missionDynamicInfo or nil
    return dynamicInfo ~= nil and dynamicInfo.isMultiplayer ~= true
end

-- One permission check for both paths. "any" skips the farm rules (the
-- sender is still resolved and passed on); "vehicleOwner" and "farmManager"
-- require the sender's farm to be the target farm, and "farmManager"
-- additionally the farm manager flag of the sender.
function M.canManageFarm(farmId)
    local userId, senderFarmId, farm = getSenderIdentity(nil)
    return userId ~= nil and senderFarmId == farmId and getIsFarmManager(farm, userId)
end

local function checkPermission(permission, context)
    -- Player actions always need a real player identity. Trusted systems with
    -- no player use executeServerAction and never enter this permission path.
    if context.userId == nil then
        return false
    end
    if permission == "any" then
        return true
    end
    if permission == "vehicleOwner" and context.vehicle == nil then
        return false
    end
    if context.farmId == nil or context.senderFarmId == nil then
        return false
    end
    if context.senderFarmId ~= context.farmId then
        return false
    end
    if permission == "vehicleOwner" then
        return true
    end
    return getIsFarmManager(context.senderFarm, context.userId)
end

local function getActionTarget(target)
    target = type(target) == "table" and target or {}
    local vehicle = target.vehicle
    -- The target farm is the farm of the vehicle or an explicitly requested
    -- farm; the farm of the sender never defines the target.
    local targetFarmId = nil
    if vehicle ~= nil and vehicle.getOwnerFarmId ~= nil then
        targetFarmId = vehicle:getOwnerFarmId()
    end
    if targetFarmId == nil then
        targetFarmId = target.farmId
    end
    return vehicle, targetFarmId
end

local function buildActionContext(connection, target)
    local vehicle, targetFarmId = getActionTarget(target)
    local userId, senderFarmId, senderFarm = getSenderIdentity(connection)
    return {
        farmId = targetFarmId,
        senderFarmId = senderFarmId,
        senderFarm = senderFarm,
        userId = userId,
        connection = connection,
        vehicle = vehicle
    }
end

local function buildServerActionContext(target)
    local vehicle, targetFarmId = getActionTarget(target)
    return {
        farmId = targetFarmId,
        senderFarmId = nil,
        senderFarm = nil,
        userId = nil,
        connection = nil,
        vehicle = vehicle,
        isServerAction = true
    }
end

--- Registers a player action: a request that changes state on the server.
--- validate(context, payload) and apply(context, payload) return ok, reason;
--- apply runs on the server only. The permission is "farmManager" (default),
--- "vehicleOwner" or "any".
function M.registerAction(actionId, definition)
    definition = type(definition) == "table" and definition or {}
    if actionId == nil then
        return nil, "missingStateActionId"
    end
    actions[actionId] = {
        id = actionId,
        permission = definition.permission,
        validate = definition.validate,
        apply = definition.apply
    }
    return actions[actionId]
end

--- Removes a registered player action. Existing state is unaffected.
function M.unregisterAction(actionId)
    if actions[actionId] == nil then
        return false
    end
    actions[actionId] = nil
    return true
end

local function executeActionDefinition(action, context, payload)
    if action.validate ~= nil then
        local ok, reason = action.validate(context, payload)
        if ok ~= true then
            return false, reason or "actionRejected"
        end
    end
    if action.apply == nil then
        return true
    end
    local ok, reason = action.apply(context, payload)
    if ok ~= true then
        return false, reason or "actionRejected"
    end
    return true
end

--- Runs one action on the server: permission check, then validate and apply.
--- Returns ok, reason.
function M.executeAction(context, actionId, payload)
    local action = actions[actionId]
    if action == nil then
        return false, "actionNotFound"
    end
    if not checkPermission(action.permission or "farmManager", context) then
        return false, "permissionDenied"
    end
    return executeActionDefinition(action, context, payload)
end

--- Runs a trusted internal action without player permission checks. Server
--- only; the action validator still runs, and context.isServerAction is true
--- while context.userId is nil. Returns ok, reason.
function M.executeServerAction(actionId, payload, target)
    if not getIsServer() then
        return false, "serverOnly"
    end
    payload = payload or {}
    local valid, reason = M.validateData(payload)
    if not valid then
        return false, reason or "invalidPayload"
    end
    local action = actions[actionId]
    if action == nil then
        return false, "actionNotFound"
    end
    return executeActionDefinition(action, buildServerActionContext(target), payload)
end

--- Requests a state change from the target {vehicle = ..., farmId = ...}.
--- On the host and in single player the action runs directly through the
--- same permission check and validation; on a client it travels to the
--- server and callback(ok, reason) reports the result. Reason codes reach
--- the player as ads_ws_error_<reason> (see getErrorMessage).
function M.requestAction(actionId, payload, target, callback)
    local valid, reason = M.validateData(payload or {})
    if not valid then
        deliverResult(callback, false, reason or "invalidPayload")
        return false, reason
    end
    if getIsServer() then
        local ok, actionReason = M.executeAction(
            buildActionContext(nil, target),
            actionId,
            payload or {}
        )
        deliverResult(callback, ok, actionReason)
        return ok, actionReason
    end
    local connection = g_client ~= nil and g_client:getServerConnection() or nil
    if connection == nil then
        deliverResult(callback, false, "serverOnly")
        return false, "serverOnly"
    end
    nextRequestId = nextRequestId % 65535 + 1
    local payloadString, serializeReason = M.serializeData(payload or {})
    if payloadString == nil then
        deliverResult(callback, false, serializeReason or "invalidPayload")
        return false, serializeReason
    end
    pendingActionCallbacks[nextRequestId] = callback
    connection:sendEvent(ADS_WorkshopActionEvent.newRequest(
        actionId,
        nextRequestId,
        type(target) == "table" and target.vehicle or nil,
        payloadString,
        type(target) == "table" and target.farmId or nil
    ))
    return true
end

--- Server side of ADS_WorkshopActionEvent: decodes and validates the payload
--- and runs the requested action for the sending connection; returns
--- requestId, ok, reason. An invalid payload never reaches the action.
function M.handleActionRequest(event, connection)
    local payload = M.decodeAndValidate(event.payload)
    if payload == nil then
        return event.requestId, false, "invalidPayload"
    end
    local context = buildActionContext(connection, {vehicle = event.vehicle, farmId = event.farmId})
    local ok, reason = M.executeAction(context, event.actionId, payload)
    -- Flush only this farm's pending record on the ordered connection before
    -- unlocking a partner toggle or asking a manager to review a changed plan.
    local moduleId
    if ok and event.actionId == "setServicePartner" then
        moduleId = ADS_Workshop.SERVICE_PARTNERS_MODULE
    elseif not ok and ADS_OwnWorkshop ~= nil
        and ((reason == "ownPlanChanged" and event.actionId == ADS_OwnWorkshop.ACTION_START_PLAN)
            or (reason == "ownPlanDependency" and event.actionId == ADS_OwnWorkshop.ACTION_CANCEL_PLAN_ITEM)) then
        moduleId = ADS_OwnWorkshop.STATE_MODULE
    end
    if moduleId ~= nil and g_server ~= nil then
        local scopeKey = normalizeScopeKey(stateModules[moduleId], context.farmId)
        local key = getSyncKey(moduleId, M.SCOPES.FARM, scopeKey)
        local record = pendingSync[key]
        if record ~= nil then
            pendingSync[key] = nil
            broadcastSync(record)
        end
    end
    return event.requestId, ok, reason
end

--- Client side of ADS_WorkshopActionEvent: delivers the result to the
--- callback of the matching requestAction call.
function M.handleActionResult(event)
    local callback = pendingActionCallbacks[event.requestId]
    pendingActionCallbacks[event.requestId] = nil
    deliverResult(callback, event.ok, event.reason)
end

--- Localized player text for an action reason code.
function M.getErrorMessage(reason)
    local key = "ads_ws_error_" .. tostring(reason or "")
    local text = g_i18n ~= nil and g_i18n:getText(key) or nil
    if text == nil or text == "" or text == key then
        return tostring(reason or "")
    end
    return text
end

-- ==========================================================
--                   WORKSHOP BUILDING TYPES
-- ==========================================================

-- One small record per building uses the existing save/join/update codec.
-- Empty defaults preserve vanilla detection for every old savegame.
M.registerModule(ADS_Workshop.SITE_TYPE_MODULE, {
    scope = M.SCOPES.SITE,
    version = 1,
    createDefault = function() return {} end,
    onChanged = function()
        if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.invalidateSiteCache ~= nil then
            ADS_OwnWorkshop.invalidateSiteCache()
        end
    end,
    shouldKeep = function(siteKey)
        return ADS_Workshop.getWorkshopSite(nil, nil, siteKey) ~= nil
    end
})

M.registerAction("setWorkshopSiteType", {
    permission = "farmManager",
    validate = function(context, payload)
        if type(payload.siteKey) ~= "string" or payload.siteKey == ""
            or not ADS_Workshop.isSiteType(payload.type) then
            return false, "invalidWorkshopType"
        end
        local ok, reason, placeable, point = ADS_Workshop.checkSiteTypeChange(
            context.vehicle, payload.siteKey, context.farmId)
        if not ok then
            return false, reason
        end
        -- Only a vanilla mobile workshop can become the own mobile workshop.
        if not ADS_Workshop.isSiteTypeAllowed(point, payload.type) then
            return false, "workshopTypeNotAllowed"
        end
        return true, nil, placeable, point
    end,
    apply = function(context, payload)
        return M.update(ADS_Workshop.SITE_TYPE_MODULE, payload.siteKey, function(data)
            data.type = payload.type
        end)
    end
})

-- Directional permissions keyed by the owner's farm and the visiting farm.
M.registerModule(ADS_Workshop.SERVICE_PARTNERS_MODULE, {
    scope = M.SCOPES.FARM,
    version = 1,
    createDefault = function() return {} end,
    onChanged = function(farmKey)
        ADS_Workshop.emit(ADS_Workshop.EVENTS.SERVICE_PARTNERS_CHANGED, farmKey)
    end
})

-- Farm IDs can be reused. Clear both directions before a new farm can
-- inherit a removed farm's grants.
function M.clearServicePartners(_, farmId)
    if not getIsServer() then return end
    local moduleId = ADS_Workshop.SERVICE_PARTNERS_MODULE
    local key = tostring(farmId)
    for scopeKey, entry in pairs(store[moduleId] or {}) do
        if entry.data ~= nil and (scopeKey == key or entry.data[key] == true) then
            M.update(moduleId, scopeKey, function(data)
                if scopeKey == key then
                    for partner in pairs(data) do data[partner] = nil end
                else
                    data[key] = nil
                end
            end)
        end
    end
end

M.registerAction("setServicePartner", {
    permission = "farmManager",
    validate = function(context, payload)
        local partner = payload.partnerFarmId
        if type(partner) ~= "number" or partner <= 0 or partner % 1 ~= 0
            or partner == context.farmId or type(payload.enabled) ~= "boolean"
            or g_farmManager:getFarmById(partner) == nil then
            return false, "invalidPayload"
        end
        return true
    end,
    apply = function(context, payload)
        return M.update(ADS_Workshop.SERVICE_PARTNERS_MODULE, context.farmId, function(data)
            data[tostring(payload.partnerFarmId)] = payload.enabled and true or nil
        end)
    end
})

M.registerAction("setGuestWorkshopAccess", {
    permission = "farmManager",
    validate = function(context, payload)
        if type(payload.siteKey) ~= "string" or payload.siteKey == "" or type(payload.enabled) ~= "boolean" then
            return false, "invalidPayload"
        end
        local placeable, point = ADS_Workshop.getWorkshopSite(nil, nil, payload.siteKey)
        if placeable == nil or placeable.getOwnerFarmId == nil
            or placeable:getOwnerFarmId() ~= context.farmId
            or ADS_Workshop.getSiteType(placeable, point) ~= AdvancedDamageSystem.WORKSHOP.OWN then
            return false, "permissionDenied"
        end
        return true
    end,
    apply = function(context, payload)
        return M.update(ADS_Workshop.SITE_TYPE_MODULE, payload.siteKey, function(data)
            data.guestFarmOwner = payload.enabled and context.farmId or nil
        end)
    end
})
