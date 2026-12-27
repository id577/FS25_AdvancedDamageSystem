-- ==========================================================
--                 SERVICE POINT OVERRIDES
-- ==========================================================
-- Model/configuration-scoped positions. The server owns multiplayer edits
-- and synchronizes revisions. Personal, server and bundled positions use
-- the same versioned XML. Configuration choices use the shop's unique saveIds.
-- Old index-based profiles are upgraded on the next save after a matching
-- vehicle is seen. Only the current shop order is known for these old profiles.
-- Personal/server positions bind to their own saved frames before automatic
-- layout. Moving an automatic candidate to a different part cannot change
-- an edit. Missing frames retain their records for recovery.
-- Catalog entries still require a matching vehicle-supplied anchor. Nodes
-- outside the component hierarchy have no repeatable path, so edits to those
-- points use the vehicle root and a distinct anchor from native root points.
-- A resolved position carries edited = true: the machine's own body never hides
-- it, and it is reachable from any side at the usual point distance.
ADS_ServicePointOverrides = ADS_ServicePointOverrides or {}
local M = ADS_ServicePointOverrides

local FILE_NAME = "servicePoints.xml"
local SERVER_FILE_NAME = "servicePointsServer.xml"
local CATALOG_PATH = g_currentModDirectory .. "xml/" .. FILE_NAME
local EXPORT_DIRECTORY = "exports/"
local EXPORT_FILE = "servicePointsExport"
local ROOT = "servicePoints"
local VERSION = 1
local MAX_COORDINATE = 1000
local mission, profiles, loadError, catalog, revisions, synchronized
local numericProfiles, pendingMigrations, numericCatalog, catalogAliases
local contexts = setmetatable({}, {__mode = "k"})
M.MAX_POINTS = 255
M.EXTERNAL_ANCHOR = "root/external"
M.RESULT = {
    OK = "ok", DENIED = "denied", UNAVAILABLE = "unavailable", INVALID = "invalid",
    STALE = "stale", BUSY = "busy", FAILED = "failed"
}
local RESULT = M.RESULT

local function sortedKeys(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function validCoordinate(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function validRecord(anchor, x, y, z)
    return type(anchor) == "string" and anchor ~= ""
        and validCoordinate(x) and validCoordinate(y) and validCoordinate(z)
end

local function getDirectory()
    return getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory
end

local function profileKey(model, variant)
    return model .. "\n" .. variant
end

function M.pointId(family, key, role)
    return family .. "/" .. key .. "/" .. role
end

local function isMultiplayer()
    local current = g_currentMission
    local info = current ~= nil and current.missionDynamicInfo or nil
    if info ~= nil then return info.isMultiplayer end
end

local function isServer()
    local current = g_currentMission
    return current ~= nil and current.getIsServer ~= nil and current:getIsServer() == true
end

function M.isLocalAdmin()
    return isServer() or (g_currentMission ~= nil and g_currentMission.isMasterUser == true)
end

local function profilePath()
    return getDirectory() .. (isMultiplayer() and SERVER_FILE_NAME or FILE_NAME)
end

local function readDocument(path)
    if not fileExists(path) then return {}, nil end
    local xmlFile = XMLFile.loadIfExists("adsServicePoints", path)
    if xmlFile == nil then return nil, "invalid" end
    local function read()
        if xmlFile:getInt(ROOT .. "#version") ~= VERSION then return nil, "version" end
        local result = {}
        local index = 0
        while xmlFile:hasProperty(string.format("%s.model(%d)", ROOT, index)) do
            local path = string.format("%s.model(%d)", ROOT, index)
            local model = xmlFile:getString(path .. "#key")
            local variant = xmlFile:getString(path .. "#variant") or ""
            if model == nil or not model:match("^[^:%c]+:[^%c]+$") or variant:find("%c") then
                return nil, "invalid"
            end
            local key = profileKey(model, variant)
            if result[key] ~= nil then return nil, "invalid" end
            local entry = {model = model, variant = variant, points = {}}
            result[key] = entry
            local pointIndex = 0
            while xmlFile:hasProperty(string.format("%s.point(%d)", path, pointIndex)) do
                if pointIndex >= M.MAX_POINTS then return nil, "invalid" end
                local pointPath = string.format("%s.point(%d)", path, pointIndex)
                local id = xmlFile:getString(pointPath .. "#id")
                local anchor = xmlFile:getString(pointPath .. "#anchor")
                local x = tonumber(xmlFile:getString(pointPath .. "#x"))
                local y = tonumber(xmlFile:getString(pointPath .. "#y"))
                local z = tonumber(xmlFile:getString(pointPath .. "#z"))
                if id == nil or id == "" or entry.points[id] ~= nil or not validRecord(anchor, x, y, z) then
                    return nil, "invalid"
                end
                entry.points[id] = {anchor = anchor, x, y, z}
                pointIndex = pointIndex + 1
            end
            index = index + 1
        end
        return result
    end
    local ok, data, err = pcall(read)
    xmlFile:delete()
    if ok then return data, err end
    return nil, "invalid"
end

local function writeDocument(path, data)
    local xmlFile = XMLFile.create("adsServicePoints", path, ROOT)
    if xmlFile == nil then return false end
    local ok, saved = pcall(function()
        xmlFile:setInt(ROOT .. "#version", VERSION)
        for i, key in ipairs(sortedKeys(data)) do
            local entry = data[key]
            local modelPath = string.format("%s.model(%d)", ROOT, i - 1)
            xmlFile:setString(modelPath .. "#key", entry.model)
            xmlFile:setString(modelPath .. "#variant", entry.variant)
            for j, id in ipairs(sortedKeys(entry.points)) do
                local point = entry.points[id]
                local pointPath = string.format("%s.point(%d)", modelPath, j - 1)
                xmlFile:setString(pointPath .. "#id", id)
                xmlFile:setString(pointPath .. "#anchor", point.anchor)
                xmlFile:setString(pointPath .. "#x", string.format("%.17g", point[1]))
                xmlFile:setString(pointPath .. "#y", string.format("%.17g", point[2]))
                xmlFile:setString(pointPath .. "#z", string.format("%.17g", point[3]))
            end
        end
        return xmlFile:save()
    end)
    xmlFile:delete()
    return ok and saved ~= false and fileExists(path)
end

local function matchesDocument(path, expected)
    local actual = readDocument(path)
    if actual == nil then return false end
    for key, entry in pairs(actual) do
        local expectedEntry = expected[key]
        if expectedEntry == nil then return false end
        for id, point in pairs(entry.points) do
            local other = expectedEntry.points[id]
            if other == nil or other.anchor ~= point.anchor
                or other[1] ~= point[1] or other[2] ~= point[2] or other[3] ~= point[3] then return false end
        end
    end
    for key, entry in pairs(expected) do
        if actual[key] == nil then return false end
        for id in pairs(entry.points) do
            if actual[key].points[id] == nil then return false end
        end
    end
    return true
end

-- Group only scopes with remaining indices. One vehicle supplies the shop
-- options for every saved configuration of that model, including unowned ones.
local function indexNumeric(index, key, entry)
    if entry ~= nil and entry.variant:find("=%d") then
        local variants = index[entry.model] or {}
        variants[key] = entry.variant
        index[entry.model] = variants
    end
end

local function getProfiles()
    if mission ~= g_currentMission then
        mission, profiles, loadError = g_currentMission, nil, nil
        revisions, synchronized = {}, false
        numericProfiles, pendingMigrations = {}, {}
        contexts = setmetatable({}, {__mode = "k"})
    end
    if g_currentMission == nil or g_currentMission.getIsServer == nil then return nil end
    if not isServer() then
        profiles = profiles or {}
        return profiles
    end
    if isMultiplayer() == nil then return nil end
    if profiles == nil then
        local path = profilePath()
        profiles, loadError = readDocument(path)
        if loadError == "invalid" and fileExists(path .. ".bak") then
            profiles, loadError = readDocument(path .. ".bak")
            if profiles ~= nil and Logging ~= nil then
                Logging.warning("[ADS ServicePoints] Restored point overrides from %s.bak", path)
            end
        end
        if profiles == nil then
            profiles = {}
            if Logging ~= nil then Logging.warning("[ADS ServicePoints] Cannot read %s (%s)", path, tostring(loadError)) end
        end
        for key, entry in pairs(profiles) do indexNumeric(numericProfiles, key, entry) end
    end
    return profiles
end

local function getCatalog()
    if catalog == nil then
        local err
        catalog, err = readDocument(CATALOG_PATH)
        if catalog == nil then
            catalog = {}
            if Logging ~= nil then
                Logging.warning("[ADS ServicePoints] Cannot read %s (%s)", CATALOG_PATH, tostring(err))
            end
        end
        numericCatalog, catalogAliases = {}, {}
        for key, entry in pairs(catalog) do indexNumeric(numericCatalog, key, entry) end
    end
    return catalog
end

-- FS25 stores configurations as indices at runtime. Prefix the saveId even
-- when it is numeric so it cannot collide with an old index. Without an ID,
-- or if the author reused one, keep the choices separate by index.
local function getSelector(options, index)
    local selected = options and options[index]
    local id = selected and selected.saveId
    if type(id) ~= "string" or id == "" then return index end
    for i, option in ipairs(options) do
        if i ~= index and option.saveId == id then return index end
    end
    return "@" .. ADS_Utils.encodeDelimitedString(id)
end

-- Tagged selectors are already stable. Replace only plain indices, including
-- those in mixed scopes where another configuration already has a saveId.
local function stableVariant(variant, options)
    if options == nil then return variant end
    return (variant:gsub("([^;]+)", function(selector)
        local name, index = selector:match("^([^=]+)=(%d+)$")
        if name then return name .. "=" .. getSelector(options[name], tonumber(index)) end
    end))
end

local function bindVariants(index, aliases, model, options)
    local variants = index[model]
    for key, variant in pairs(variants) do
        local stable = stableVariant(variant, options)
        if stable ~= variant then
            aliases[profileKey(model, stable)] = {legacyKey = key, variant = stable}
        end
    end
    index[model] = nil
end

local function buildContext(vehicle, refresh, requiredModel)
    local context = contexts[vehicle]
    if not refresh and context ~= nil and context.configurations == vehicle.configurations then return context end
    local model = ADS_VehicleProfile.getCatalogKey(vehicle)
    if model == nil or (requiredModel ~= nil and model ~= requiredModel) then return nil end
    local configs = vehicle.configurations or {}
    local item = vehicle.configFileName and g_storeManager and g_storeManager.getItemByXMLFilename
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local options = item and item.configurations
    local indices = {}
    for _, name in ipairs(sortedKeys(configs)) do
        local index = configs[name]
        if type(index) == "number" and name ~= "baseColor" and name ~= "rimColor"
            and not name:match("^designColor%d*$") then
            indices[#indices + 1] = name .. "=" .. index
        end
    end
    local variant = stableVariant(table.concat(indices, ";"), options)
    local key = profileKey(model, variant)
    if context ~= nil and context.key == key and context.configurations == vehicle.configurations then
        context.options = options
        return context
    end
    context = {model = model, variant = variant, key = key,
        modelKey = profileKey(model, "*"), options = options,
        configurations = vehicle.configurations, anchors = {}, warned = {}, resolved = {}}
    contexts[vehicle] = context
    return context
end

local function getContext(vehicle, refresh, requiredModel)
    local context = buildContext(vehicle, refresh, requiredModel)
    -- A catalog or an initial network snapshot may arrive after the vehicle.
    if context ~= nil and context.options ~= nil then
        local model = context.model
        if numericProfiles and numericProfiles[model] then
            bindVariants(numericProfiles, pendingMigrations, model, context.options)
        end
        if numericCatalog and numericCatalog[model] then
            bindVariants(numericCatalog, catalogAliases, model, context.options)
        end
    end
    return context
end

-- A client may have received a numeric snapshot before the server upgraded
-- it. A later authoritative revision (even an empty reset) supersedes it.
local function getProfile(context)
    local entry = profiles[context.key]
    if entry ~= nil or revisions[context.key] ~= nil then return entry end
    local alias = pendingMigrations[context.key]
    return alias and profiles[alias.legacyKey]
end

function M.canSave(vehicle)
    return vehicle ~= nil and M.isLocalAdmin() and getProfiles() ~= nil and loadError == nil
        and (isServer() or synchronized) and getContext(vehicle) ~= nil
end

function M.getEditVersion(vehicle)
    if getProfiles() == nil or vehicle == nil then return nil end
    local context = getContext(vehicle, true)
    if context ~= nil then return context.key, revisions[context.key] or 0 end
end

function M.getAnchor(vehicle, node)
    if node == vehicle.rootNode then return "root" end
    local context = getContext(vehicle)
    if context == nil or node == nil or node == 0 then return nil end
    if context.anchors[node] ~= nil then return context.anchors[node] end
    local steps = {}
    local current = node
    while current ~= 0 and current ~= getRootNode() do
        for i, component in ipairs(vehicle.components or {}) do
            if component.node == current then
                local anchor = "component/" .. i .. "/" .. getName(current)
                for j = #steps, 1, -1 do anchor = anchor .. "/" .. steps[j] end
                context.anchors[node] = anchor
                return anchor
            end
        end
        local parent = getParent(current)
        if parent == 0 then break end
        for i = 0, getNumOfChildren(parent) - 1 do
            if getChildAt(parent, i) == current then
                local name = getName(current)
                steps[#steps + 1] = i .. ":" .. #name .. ":" .. name
                break
            end
        end
        current = parent
    end
    context.anchors[node] = M.EXTERNAL_ANCHOR
    return M.EXTERNAL_ANCHOR
end

local function getRecord(data, key, id)
    local entry = data ~= nil and data[key] or nil
    return entry ~= nil and entry.points[id] or nil
end

-- Inverse of getAnchor. Verify the whole indexed path, including the byte
-- lengths: node names may contain separators and need not be unique.
local function findSavedNode(vehicle, anchor)
    if anchor == "root" or anchor == M.EXTERNAL_ANCHOR then return vehicle.rootNode, vehicle.rootNode end
    local index, pos = anchor:match("^component/(%d+)/()")
    local component = index and vehicle.components and vehicle.components[tonumber(index)]
    local node = component and component.node
    if node == nil or node == 0 or (entityExists ~= nil and not entityExists(node)) then return end
    local name = getName(node)
    if anchor:sub(pos, pos + #name - 1) ~= name then return end
    pos = pos + #name
    while pos <= #anchor do
        local start, last, child, length = anchor:find("/(%d+):(%d+):", pos)
        if start ~= pos then return end
        child, length = tonumber(child), tonumber(length)
        if child >= getNumOfChildren(node) or length > #anchor - last then return end
        node = getChildAt(node, child)
        if node == nil or node == 0 or getName(node) ~= anchor:sub(last + 1, last + length) then return end
        pos = last + length + 1
    end
    return node, component.node
end

-- One immutable set per vehicle and profile revision. Never call a service
-- point getter here: those getters use the set while constructing geometry.
local function bindPosition(context, vehicle, entry, id)
    if context.boundEntry ~= entry then
        context.boundEntry, context.positions, context.missing, context.complete = entry, {}, nil, false
    end
    if context.positions[id] or (context.missing and context.missing[id]) then return context.positions[id] end
    local record = entry.points[id]
    local node, component = findSavedNode(vehicle, record.anchor)
    if node == nil then
        context.missing = context.missing or {}
        context.missing[id] = true
        if not context.warned[record] and Logging ~= nil then
            context.warned[record] = true
            Logging.warning("[ADS ServicePoints] %s: missing saved anchor for %s (%s)", context.model, id, record.anchor)
        end
        return nil
    end
    local family, key = id:match("^([^/]+)/([^/]+)/[^/]+$")
    local position = {record[1], record[2], record[3], node = node, component = component,
        family = family, key = key}
    context.positions[id] = position
    return position
end

function M.getSavedPositions(vehicle)
    local data = getProfiles()
    if data == nil or next(data) == nil then return end
    local context = getContext(vehicle)
    local entry = context and getProfile(context)
    if entry == nil or next(entry.points) == nil then return end
    if context.boundEntry ~= entry or not context.complete then
        for id in pairs(entry.points) do bindPosition(context, vehicle, entry, id) end
        context.complete = true
    end
    return context.positions, context.missing
end

-- A geometry reset can follow a scene or vehicle setup change without a
-- profile revision. Do not retain frame IDs or resolved copies across it.
function M.resetAnchors(vehicle)
    if vehicle == nil then
        contexts = setmetatable({}, {__mode = "k"})
        return
    end
    local context = contexts[vehicle]
    if context == nil then return end
    context.anchors, context.resolved = {}, {}
    context.boundEntry, context.positions, context.missing = nil, nil, nil
end

local function resolveRecord(context, vehicle, id, offset, saved, source, position)
    if saved == nil then return nil end
    local cached = context.resolved[id]
    if cached ~= nil and cached.saved == saved and cached.base == offset then return cached.offset end
    if position == nil and saved.anchor ~= M.getAnchor(vehicle, offset.node or vehicle.rootNode) then
        if not context.warned[saved] then
            context.warned[saved] = true
            if Logging ~= nil then
                Logging.warning("[ADS ServicePoints] %s: anchor changed for %s (%s)", context.model, id, source)
            end
        end
        return nil
    end
    local resolved = {}
    for key, value in pairs(offset) do resolved[key] = value end
    resolved[1], resolved[2], resolved[3] = saved[1], saved[2], saved[3]
    if position ~= nil and position.node ~= (offset.node or vehicle.rootNode) then
        resolved.node = position.node
    end
    -- Tells placed points from automatic ones, whose own panel can hide them.
    resolved.edited = true
    if saved.anchor == M.EXTERNAL_ANCHOR then
        -- Preserve the distinct anchor for validation when reopening the editor.
        resolved.node, resolved.saveAnchor = vehicle.rootNode, saved.anchor
    end
    -- A saved position replaces the automatic approach for single-role points.
    resolved.exteriorReach, resolved.headerReach = nil, nil
    if resolved.exteriorSide ~= nil then
        local x = resolved[1]
        if resolved.node ~= nil and resolved.node ~= vehicle.rootNode then
            x = localToLocal(resolved.node, vehicle.rootNode, resolved[1], resolved[2], resolved[3])
        end
        local center = vehicle.size ~= nil and vehicle.size.widthOffset or 0
        resolved.exteriorSide = x < center and -1 or 1
    end
    context.resolved[id] = {saved = saved, base = offset, offset = resolved}
    return resolved
end

function M.resolve(vehicle, id, offset, defaultsOnly)
    if offset == nil then return nil end
    local data = not defaultsOnly and getProfiles() or nil
    local bundled = getCatalog()
    if (data == nil or next(data) == nil) and next(bundled) == nil then return offset end
    local context = getContext(vehicle)
    if context == nil then return offset end
    local entry = data and getProfile(context)
    if entry ~= nil and entry.points[id] ~= nil then
        local position = bindPosition(context, vehicle, entry, id)
        if position ~= nil then
            return resolveRecord(context, vehicle, id, offset, entry.points[id], "profile", position)
        end
    end
    local alias = catalogAliases[context.key]
    local published = getRecord(bundled, context.key, id) or (alias and getRecord(bundled, alias.legacyKey, id))
    return resolveRecord(context, vehicle, id, offset, published, "catalog variant")
        or resolveRecord(context, vehicle, id, offset, getRecord(bundled, context.modelKey, id), "catalog model")
        or offset
end

-- Stage upgrades with the edit so the backup retains the original keys.
local function updatedProfiles()
    local updated = {}
    for key, entry in pairs(profiles) do updated[key] = entry end
    for key, alias in pairs(pendingMigrations) do
        local entry = profiles[alias.legacyKey]
        updated[alias.legacyKey] = nil
        updated[key] = profiles[key] or {model = entry.model, variant = alias.variant, points = entry.points}
    end
    return updated
end

local function persist(updated)
    local directory = getDirectory()
    createFolder(directory)
    local path = profilePath()
    local backup = path .. ".bak"
    if fileExists(path) and not matchesDocument(backup, profiles)
        and not (writeDocument(backup, profiles) and matchesDocument(backup, profiles)) then
        return false
    end
    if not writeDocument(path, updated) or not matchesDocument(path, updated) then
        if fileExists(path) then writeDocument(path, profiles) end
        return false
    end
    profiles, pendingMigrations = updated, {}
    return true
end

function M.savePendingMigrations()
    if mission ~= g_currentMission or not isServer() or loadError ~= nil
        or pendingMigrations == nil or next(pendingMigrations) == nil then return end
    local saved = persist(updatedProfiles())
    if not saved and Logging ~= nil then
        Logging.warning("[ADS ServicePoints] Could not upgrade configuration IDs in %s. Will retry on next save.", profilePath())
    end
    return saved
end

-- A false value removes a single override. Nil changes clear the whole
-- configuration. Publish only after verifying the file.
function M.save(vehicle, changes)
    if not isServer() or not M.canSave(vehicle) then return false end
    local context = getContext(vehicle)
    local previous = getProfile(context)
    local points = {}
    if changes ~= nil then
        for id, point in pairs(previous ~= nil and previous.points or {}) do points[id] = point end
        for id, value in pairs(changes) do
            if value == false then
                points[id] = nil
            elseif validRecord(value.anchor, value[1], value[2], value[3]) then
                points[id] = value
            else
                return false
            end
        end
    end
    local updated = updatedProfiles()
    updated[context.key] = next(points) ~= nil and {model = context.model, variant = context.variant, points = points} or nil
    return persist(updated)
end

function M.canExport(vehicle)
    if vehicle == nil or not M.isLocalAdmin() then return false end
    local data = getProfiles()
    if (not isServer() and not synchronized) or data == nil or loadError ~= nil then return false end
    local context = getContext(vehicle)
    return context ~= nil and getProfile(context) ~= nil
end

-- Export the saved positions for this vehicle's exact configuration.
function M.export(vehicle)
    if not M.canExport(vehicle) then return nil end
    local context = getContext(vehicle)
    local data = {[context.key] = {model = context.model, variant = context.variant, points = getProfile(context).points}}
    local directory = getDirectory() .. EXPORT_DIRECTORY
    createFolder(getDirectory())
    createFolder(directory)
    local path = directory .. EXPORT_FILE .. ".xml"
    local index = 1
    while fileExists(path) do
        index = index + 1
        path = string.format("%s%s-%d.xml", directory, EXPORT_FILE, index)
    end
    if writeDocument(path, data) and matchesDocument(path, data) then return path end
    if Logging ~= nil then Logging.warning("[ADS ServicePoints] Could not write export %s", path) end
end

local function getAffectedVehicles(key, target)
    local affected = {}
    local model = key:match("^(.-)\n")
    local function add(vehicle)
        if type(vehicle) ~= "table" or vehicle.isDeleted or vehicle.isDeleting or vehicle.adsPointEditorPreview then return end
        local context = getContext(vehicle, true, model)
        local alias = context and pendingMigrations[context.key]
        if context ~= nil and (context.key == key or (alias and alias.legacyKey == key)) then affected[vehicle] = true end
    end
    if target ~= nil then add(target) end
    local system = g_currentMission.vehicleSystem
    if system ~= nil then
        local vehicles = system.getVehicles ~= nil and system:getVehicles() or system.vehicles
        for _, vehicle in pairs(vehicles or {}) do add(vehicle) end
    end
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do add(vehicle) end
    return affected
end

local function invalidate(vehicles)
    for vehicle in pairs(vehicles) do ADS_ServicePoints.resetGeometryCache(vehicle) end
end

local function canEditVehicle(vehicle)
    if type(vehicle) ~= "table" or vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion
        or vehicle.adsPointEditorPreview or vehicle.rootNode == nil or vehicle.rootNode == 0
        or not entityExists(vehicle.rootNode) then return false end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities ~= nil
            and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded())
    end
    return ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
end

local function validateChanges(vehicle, changes, previous)
    if type(changes) ~= "table" or next(changes) == nil then return false end
    local count = 0
    for id in pairs(previous or {}) do
        if changes[id] == nil then count = count + 1 end
    end
    for id, point in pairs(changes) do
        count = count + 1
        if count > M.MAX_POINTS or type(id) ~= "string" or type(point) ~= "table"
            or not validRecord(point.anchor, point[1], point[2], point[3])
            or math.abs(point[1]) > MAX_COORDINATE or math.abs(point[2]) > MAX_COORDINATE
            or math.abs(point[3]) > MAX_COORDINATE then return false end
        -- Check applicability and the current frame on the server. An unsaved
        -- role (e.g. reach) can inherit the frame of a saved marker.
        local offset = ADS_ServicePoints.getEditableOffset(vehicle, id, false)
        local anchor = offset ~= nil and (offset.saveAnchor or M.getAnchor(vehicle, offset.node or vehicle.rootNode)) or nil
        if anchor ~= point.anchor then return false end
    end
    return true
end

function M.handleRequest(vehicle, key, revision, changes, isAdmin)
    if not isServer() or not isAdmin then return RESULT.DENIED end
    if not canEditVehicle(vehicle) or not M.canSave(vehicle) then return RESULT.UNAVAILABLE end
    local context = getContext(vehicle, true)
    if context == nil then return RESULT.UNAVAILABLE end
    local current = revisions[context.key] or 0
    if key ~= context.key or revision ~= current then return RESULT.STALE end
    local previous = getProfile(context)
    if changes ~= nil and not validateChanges(vehicle, changes, previous ~= nil and previous.points or nil) then
        return RESULT.INVALID
    end
    if changes == nil and previous == nil then return RESULT.OK, current end
    local affected = getAffectedVehicles(context.key, vehicle)
    for other in pairs(affected) do
        if ADS_FieldDrain.isActive(other) or ADS_FieldFilters.isActive(other) then return RESULT.BUSY end
    end
    if not M.save(vehicle, changes) then return RESULT.FAILED end
    revisions[context.key] = current + 1
    invalidate(affected)
    if isMultiplayer() then
        local entry = profiles[context.key]
        ADS_ServicePointOverridesEvent.broadcast(context.model, context.variant, current + 1, entry ~= nil and entry.points or {})
    end
    return RESULT.OK, current + 1
end

function M.requestChange(vehicle, key, revision, changes, requestId)
    if not M.isLocalAdmin() then return RESULT.DENIED end
    if isServer() then return M.handleRequest(vehicle, key, revision, changes, true) end
    if not M.canSave(vehicle) then return RESULT.UNAVAILABLE end
    if not ADS_ServicePointOverridesEvent.sendRequest(vehicle, key, revision, changes, requestId) then
        return RESULT.FAILED
    end
end

function M.applyProfile(model, variant, revision, points)
    if isServer() or getProfiles() == nil then return end
    local key = profileKey(model, variant)
    if revisions[key] ~= nil and revisions[key] >= revision then return end
    revisions[key] = revision
    profiles[key] = next(points) ~= nil and {model = model, variant = variant, points = points} or nil
    indexNumeric(numericProfiles, key, profiles[key])
    invalidate(getAffectedVehicles(key))
end

function M.finishSync(writable)
    if not isServer() and getProfiles() ~= nil then
        synchronized = true
        loadError = not writable and "server" or nil
    end
end

function M.synchronize(connection)
    if connection == nil or not isServer() or not isMultiplayer() then return end
    local data = getProfiles()
    if data == nil then return end
    local event = ADS_ServicePointOverridesEvent
    for _, key in ipairs(sortedKeys(data)) do
        local entry = data[key]
        connection:sendEvent(event.newProfile(entry.model, entry.variant, revisions[key] or 0, entry.points))
    end
    -- A cleared configuration still has a revision while this mission runs.
    for _, key in ipairs(sortedKeys(revisions)) do
        if data[key] == nil then
            local model, variant = key:match("^(.-)\n(.*)$")
            connection:sendEvent(event.newProfile(model, variant, revisions[key], {}))
        end
    end
    connection:sendEvent(event.newReady(loadError == nil))
end
