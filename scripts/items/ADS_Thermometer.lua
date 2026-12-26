-- Wall instruments read server air from the face of the mount. They observe
-- established room heat and share an outdoor sample when there is no room.
-- The T20M holds raw extrema across saving and reset. Only changed readings
-- rounded to tenths of a degree go to clients. All readings are Celsius;
-- only the T20M display converts them to the local player's unit.
ADS_Thermometer = ADS_Thermometer or {}
local M = ADS_Thermometer
M.instances = {}

local serverInstances, indoorGroups = {}, {}
local outside = {members = {}}
local elapsed, weatherSampleTime, lastRevision = 0, nil, nil
local added, heatersPending = false, false

-- ==========================================================
--                       PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(ADS_WallMount, specializations)
end

function M.registerXMLPaths(schema, basePath)
    schema:register(XMLValueType.NODE_INDEX, basePath .. ".thermometer#column", "Liquid column on the analog thermometer")
    schema:register(XMLValueType.NODE_INDEX, basePath .. ".thermometer#display", "Current, minimum and maximum display")
    schema:register(XMLValueType.NODE_INDEX, basePath .. ".thermometer#reset", "Extrema reset control")
    schema:register(XMLValueType.NODE_INDEX, basePath .. ".thermometer#label", "Shape with the printed temperature unit")
    schema:register(XMLValueType.STRING, basePath .. ".thermometer#celsiusTexture", "Label diffuse texture for Celsius")
    schema:register(XMLValueType.STRING, basePath .. ".thermometer#fahrenheitTexture", "Label diffuse texture for Fahrenheit")
    schema:register(XMLValueType.STRING, basePath .. ".thermometer#celsiusSpecular", "Label specular texture for Celsius")
    schema:register(XMLValueType.STRING, basePath .. ".thermometer#fahrenheitSpecular", "Label specular texture for Fahrenheit")
end

function M.registerSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.FLOAT, basePath .. "#minimum", "Lowest recorded temperature in Celsius")
    schema:register(XMLValueType.FLOAT, basePath .. "#maximum", "Highest recorded temperature in Celsius")
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onFinalizePlacement", "onDelete", "onWriteStream", "onReadStream",
            "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
end

function M:onLoad()
    local function node(key)
        local id = self.xmlFile:getValue("placeable.thermometer#" .. key, nil, self.components, self.i3dMappings)
        if id and id ~= 0 then return id end
    end
    self.adsThermometer = {
        column = node("column"), display = node("display"), reset = node("reset"), flag = self:getNextDirtyFlag(),
        label = node("label"), unit = "C", textures = {
            C = self.xmlFile:getValue("placeable.thermometer#celsiusTexture"),
            F = self.xmlFile:getValue("placeable.thermometer#fahrenheitTexture")
        }, speculars = {
            C = self.xmlFile:getValue("placeable.thermometer#celsiusSpecular"),
            F = self.xmlFile:getValue("placeable.thermometer#fahrenheitSpecular")
        }
    }
end

local function displayReading(self)
    if self.isClient and not ADS_Utils.isHeadlessServer() then M.applyReading(self) end
end

function M:onFinalizePlacement()
    local state = self.adsThermometer
    if (not state.column and not state.display) or self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW then return end
    M.instances[self] = true
    if self.isServer then
        state.x, state.y, state.z = localToWorld(self.rootNode, 0, 0, ADS_Config.ROOM_PROBE.THERMOMETER.FRONT_OFFSET_M)
        serverInstances[self], added = true, true
    end
    if state.display and self.isClient and not ADS_Utils.isHeadlessServer() then
        g_messageCenter:subscribe(MessageType.SETTING_CHANGED[GameSettings.SETTING.USE_FAHRENHEIT], displayReading, self)
    end
    displayReading(self)
end

local function unwatch(state)
    local group = state.group
    if group then
        group.members[state] = nil
        if group ~= outside and not next(group.members) then
            local heat = state.site.heat
            heat.thermometerZones[state.zone] = nil
            if not next(heat.thermometerZones) then heat.thermometerZones = nil end
            indoorGroups[group] = nil
        end
    end
    state.zone, state.site, state.group = nil, nil, nil
end

function M:onDelete()
    if serverInstances[self] then unwatch(self.adsThermometer) end
    if g_messageCenter then
        g_messageCenter:unsubscribe(MessageType.SETTING_CHANGED[GameSettings.SETTING.USE_FAHRENHEIT], self)
    end
    M.instances[self], serverInstances[self] = nil, nil
end

function M.clear()
    for self in pairs(serverInstances) do unwatch(self.adsThermometer) end
    M.instances, serverInstances = {}, {}
    outside = {members = {}}
    elapsed, weatherSampleTime, lastRevision = 0, nil, nil
    added, heatersPending = false, false
end

-- ==========================================================
--                        SERVER SAMPLING
-- ==========================================================

local function recordExtrema(state, minimum, maximum)
    if state.display then
        state.minimum = math.min(state.minimum or minimum, minimum)
        state.maximum = math.max(state.maximum or maximum, maximum)
    end
end

local function flushBounds(group)
    if not group or group.minimum == nil then return end
    for state in pairs(group.members) do recordExtrema(state, group.minimum, group.maximum) end
    group.minimum, group.maximum = nil, nil
end

local function resolve(state, pendingHeaters)
    pendingHeaters = pendingHeaters and state.current == nil
    local revision = ADS_RoomHeating.thermometerRevision
    if state.revision == revision and state.pendingHeaters == pendingHeaters then return end
    state.revision, state.pendingHeaters = revision, pendingHeaters

    local zone, site, pending = ADS_RoomHeating.findThermometerZone(state.x, state.y, state.z)
    if pendingHeaters then zone, site = nil, nil end
    local useOutside = not zone and not pending and not pendingHeaters
    if (zone and zone == state.zone) or (useOutside and state.group == outside) then return end
    unwatch(state)
    if zone then
        local heat = site.heat
        heat.thermometerZones = heat.thermometerZones or {}
        local group = heat.thermometerZones[zone]
        if not group then
            group = {members = {}}
            heat.thermometerZones[zone], indoorGroups[group] = group, true
        end
        state.zone, state.site, state.group = zone, site, group
    elseif useOutside then
        state.group = outside
    end
    if state.group then state.group.members[state] = true end
end

local function readOutside(now)
    local value = ADS_Thermal.getEnvironmentTemperature()
    outside.value, weatherSampleTime = value, now
    outside.minimum = math.min(outside.minimum or value, value)
    outside.maximum = math.max(outside.maximum or value, value)
end

local function readCurrent(state)
    if state.zone then return state.zone.temperature end
    if state.group == outside then return outside.value end
end

local function quantize(value)
    if value ~= nil then return math.floor((value + 80) * 10 + 0.5) end
end

local function publish(self)
    local state = self.adsThermometer
    local current = quantize(state.current)
    if current == nil then return end
    local minimum, maximum = quantize(state.minimum), quantize(state.maximum)
    if state.sentCurrent == current and state.sentMin == minimum and state.sentMax == maximum then return end
    state.sentCurrent, state.sentMin, state.sentMax = current, minimum, maximum
    self:raiseDirtyFlags(state.flag)
    displayReading(self)
end

local function hasPendingHeaters()
    return ADS_WallHeater and ADS_WallHeater.hasPendingConnections() or false
end

function M.update(dt)
    if not next(serverInstances) or not g_currentMission or not g_currentMission.isMissionStarted then return end
    local cfg = ADS_Config.ROOM_PROBE.THERMOMETER
    local now = ADS_RoomProbe.gameTimeMs()
    elapsed = elapsed + dt
    local pending = hasPendingHeaters()
    local revision = ADS_RoomHeating.thermometerRevision
    local update = added or revision ~= lastRevision or pending ~= heatersPending or elapsed >= cfg.UPDATE_MS

    -- Check weather at a shared game-time cadence while the clock is fast.
    -- Publish all instruments at the usual real-time cadence.
    if update or (now and (not weatherSampleTime or now < weatherSampleTime or now - weatherSampleTime >= cfg.WEATHER_SAMPLE_GAME_MS)) then
        readOutside(now)
    end
    if not update then return end
    elapsed = elapsed % cfg.UPDATE_MS
    added, lastRevision, heatersPending = false, revision, pending
    flushBounds(outside)
    for group in pairs(indoorGroups) do flushBounds(group) end
    for self in pairs(serverInstances) do
        local state = self.adsThermometer
        resolve(state, pending)
        local value = readCurrent(state)
        if value ~= nil then
            state.current = value
            recordExtrema(state, value, value)
        end
        publish(self)
    end
end

function M.reset(self)
    if not serverInstances[self] then return false end
    local state = self.adsThermometer
    if not state.reset or not state.display or state.current == nil then return false end
    resolve(state, hasPendingHeaters())
    -- Close the current interval before resetting one instrument. Other
    -- observers of the same room keep the readings up to this instant.
    if state.site then
        ADS_RoomProbe.flushHeat(state.site)
    elseif state.group == outside then
        readOutside(ADS_RoomProbe.gameTimeMs())
    end
    flushBounds(state.group)
    local value = readCurrent(state) or state.current
    state.current, state.minimum, state.maximum = value, value, value
    publish(self)
    return true
end

-- ==========================================================
--                         SAVEGAME
-- ==========================================================

function M:saveToXMLFile(xmlFile, key)
    local state = self.adsThermometer
    if not self.isServer or not state.display then return end
    if state.site then ADS_RoomProbe.flushHeat(state.site) end
    flushBounds(state.group)
    if state.minimum ~= nil then
        xmlFile:setValue(key .. "#minimum", state.minimum)
        xmlFile:setValue(key .. "#maximum", state.maximum)
    end
end

function M:loadFromXMLFile(xmlFile, key, reset)
    local state = self.adsThermometer
    if not self.isServer or not state.display or reset then return end
    local minimum, maximum = xmlFile:getValue(key .. "#minimum"), xmlFile:getValue(key .. "#maximum")
    if type(minimum) == "number" and type(maximum) == "number" and minimum >= -80 and maximum <= 80 and minimum <= maximum then
        state.minimum, state.maximum = minimum, maximum
    end
end

-- ==========================================================
--                         REPLICATION
-- ==========================================================

local function writeReading(self, streamId)
    local state = self.adsThermometer
    if not streamWriteBool(streamId, state.sentCurrent ~= nil) then return end
    streamWriteUIntN(streamId, state.sentCurrent, 11)
    if state.display then
        streamWriteUIntN(streamId, state.sentMin, 11)
        streamWriteUIntN(streamId, state.sentMax, 11)
    end
end

local function readReading(self, streamId)
    if not streamReadBool(streamId) then return end
    local state = self.adsThermometer
    state.current = streamReadUIntN(streamId, 11) / 10 - 80
    if state.display then
        state.minimum = streamReadUIntN(streamId, 11) / 10 - 80
        state.maximum = streamReadUIntN(streamId, 11) / 10 - 80
    end
    displayReading(self)
end

function M:onWriteStream(streamId)
    writeReading(self, streamId)
end

function M:onReadStream(streamId)
    readReading(self, streamId)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    if streamWriteBool(streamId, bit32.btest(dirtyMask, self.adsThermometer.flag)) then writeReading(self, streamId) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then readReading(self, streamId) end
end

-- ==========================================================
--                     INSTRUMENT FACES
-- ==========================================================

-- The T-20M mesh encodes one row per 23 UV slots. Bits 0..6 are
-- segments A..G, with separate minus positions for one and two digits.
-- From 100 degrees the shader stands both minus bars up as a leading 1.
local DIGITS = {[0]=63, 6, 91, 79, 102, 109, 125, 7, 127, 111}

local function setDigits(node, name, value)
    value = math.max(-999, math.min(1999, value))
    local magnitude = math.abs(value)
    local tens = math.floor(magnitude / 100) % 10
    local sign = value < 0 and (tens == 0 and 1 or 2) or magnitude >= 1000 and 4 or 0
    setShaderParameter(node, name, (tens > 0 or magnitude >= 1000) and DIGITS[tens] or 0,
        DIGITS[math.floor(magnitude / 10) % 10], DIGITS[magnitude % 10], sign, false)
end

-- The unit is printed on the housing, in both the diffuse and the specular
-- texture. The paint keeps its own material, so replace just these two maps
-- and only when the unit changes.
local function showUnit(self, state)
    local _, unit = ADS_Utils.getDisplayTemperature(0)
    if state.unit == unit or not state.label then return end
    state.unit = unit
    local diffuse = Utils.getFilename(state.textures[unit], self.baseDirectory)
    local specular = Utils.getFilename(state.speculars[unit], self.baseDirectory)
    local material = setMaterialDiffuseMapFromFile(getMaterial(state.label, 0), diffuse, false, true, false)
    setMaterial(state.label, setMaterialGlossMapFromFile(material, specular, false, false, false), 0)
end

-- Convert the replicated tenths so every client rounds the same reading.
local function displayTenths(value)
    return math.floor(ADS_Utils.getDisplayTemperature((quantize(value) - 800) / 10) * 10 + 0.5)
end

function M.applyReading(self)
    local state = self.adsThermometer
    if state.display then showUnit(self, state) end
    local node = state.column or state.display
    local ready = state.current ~= nil
    if state.visible ~= ready then
        setVisibility(node, ready)
        state.visible = ready
    end
    if not ready then return end

    if state.column then
        local current = quantize(state.current) - 800
        -- The mesh spans 111.25 mm from its pivot at the bulb. Zero is
        -- 81 mm above the pivot and each Celsius division is 2.42 mm.
        local bounded = math.max(-200, math.min(500, current))
        if state.shownCurrent ~= bounded then
            setScale(node, 1, (81 + bounded * 0.242) / 111.25, 1)
            state.shownCurrent = bounded
        end
        return
    end

    local current = displayTenths(state.current)
    local minimum, maximum = displayTenths(state.minimum), displayTenths(state.maximum)
    if current ~= state.shownCurrent then setDigits(node, "currentDigits", current) end
    if minimum ~= state.shownMin then setDigits(node, "minimumDigits", minimum) end
    if maximum ~= state.shownMax then setDigits(node, "maximumDigits", maximum) end
    state.shownCurrent, state.shownMin, state.shownMax = current, minimum, maximum
end
