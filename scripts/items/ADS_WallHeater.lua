-- Shared W/M heater controls, thermostat, presentation and room persistence.
-- External thermostats temporarily own power, target and schedule. Only
-- the live settings and lock replicate. Saves retain the idle manual setup.
-- Fixed units use building power. ADS_PortableHeater tracks cords and motion.
-- Only the server registers heat sources. One appliance per site carries the
-- room snapshot for saving and on-demand diagnostics. Only controls,
-- room warnings and blower state replicate with the appliance.
-- ADS_RoomDiagnosticEvent reads a consistent published snapshot. Compact
-- readings are self-describing even if a previous reply was lost.
-- Expose saved room anchors while their appliance still awaits installation.
-- Controls click on confirmed input. The server thermostat and daily timer
-- drive the impellers, blower loop and heat output even with an open gate.
-- Unresolved rooms use outdoor air and report the reason at the switch.
-- Fan and outdoor loads are constant between state changes. The room
-- solver meters appliances assigned to thermostat stages.
-- Retry on a nearby building change or reactivation, never on a timer.
ADS_WallHeater = ADS_WallHeater or {}
local M = ADS_WallHeater
M.instances = {}
M.restoring = {}
local pending, running, outdoors = {}, {}, {}
local scheduled, scheduleHour = {}, nil
local layoutRevision = 0
local outdoorMs = 0
local NO_ROOM, ROOM_LIMIT = "ads_roomHeater_noRoom", "ads_roomHeater_roomLimit"
local HOUR_MS, HOURS_PER_DAY = 3600000, 24

-- ==========================================================
--                     PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(PlaceablePlacement, specializations)
end

function M.registerXMLPaths(schema, basePath)
    M.registerHeaterXML(schema, basePath .. ".roomHeater")
end

function M.registerHeaterXML(schema, path)
    schema:register(XMLValueType.FLOAT, path .. "#powerKW", "Rated heating power in kW")
    schema:register(XMLValueType.STRING, path .. "#soundId", "ADS blower loop ID")
    for _, name in ipairs({"control", "thermostat", "outlet", "fan", "secondFan"}) do
        schema:register(XMLValueType.NODE_INDEX, path .. "#" .. name, "Room heater " .. name)
    end
end

function M.registerSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.BOOL, basePath .. "#enabled", "Heater switch", false)
    schema:register(XMLValueType.INT, basePath .. "#mode", "Fan, half or full power")
    schema:register(XMLValueType.INT, basePath .. "#target", "Thermostat setting (C)")
    schema:register(XMLValueType.BOOL, basePath .. "#timerEnabled", "Daily timer switch", false)
    schema:register(XMLValueType.INT, basePath .. "#startHour", "Daily timer start hour")
    schema:register(XMLValueType.INT, basePath .. "#stopHour", "Daily timer stop hour")
    schema:register(XMLValueType.BOOL, basePath .. "#satisfied", "Waiting for thermostat restart")
    for _, name in ipairs({"x", "y", "z", "temperature"}) do
        schema:register(XMLValueType.FLOAT, basePath .. ".bay(?)#" .. name, "Saved room " .. name)
    end
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onFinalizePlacement", "onOwnerChanged", "onDelete", "onWriteStream", "onReadStream",
            "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
end

function M:onLoad()
    M.init(self, "placeable.roomHeater", false)
end

function M.init(self, path, portable)
    local function node(key)
        local id = self.xmlFile:getValue(path .. "#" .. key, nil, self.components, self.i3dMappings)
        if id and id ~= 0 then return id end
    end
    self.adsWallHeater = {
        power = self.xmlFile:getValue(path .. "#powerKW", 0), enabled = false,
        portable = portable, supplied = not portable, outlet = node("outlet"), thermostat = node("thermostat"),
        mode = 3, target = ADS_Config.ROOM_PROBE.HEAT.TARGET_C, satisfied = false,
        timerEnabled = false, startHour = ADS_Config.ROOM_PROBE.HEAT.TIMER_START_HOUR,
        stopHour = ADS_Config.ROOM_PROBE.HEAT.TIMER_STOP_HOUR, scheduleOpen = true,
        soundId = self.xmlFile:getValue(path .. "#soundId"),
        switch = node("control") or self.rootNode, fan = node("fan"), secondFan = node("secondFan"),
        working = false, output = 0, flag = self:getNextDirtyFlag()
    }
end

function M.selectedPower(state)
    if state.mode == 1 then return 0 end
    return state.mode == 2 and state.power * 0.5 or state.power
end

local function hasSupply(state)
    return state.enabled and (not state.portable or state.supplied)
end

local function withinHours(state, hour)
    return (hour - state.startHour) % HOURS_PER_DAY < (state.stopHour - state.startHour) % HOURS_PER_DAY
end

function M.isInSchedule(state)
    if not state.timerEnabled or state.startHour == state.stopHour then return true end
    local now = ADS_RoomProbe.gameTimeMs()
    return now ~= nil and withinHours(state, now / HOUR_MS)
end

local function connected(state)
    return hasSupply(state) and state.scheduleOpen ~= false
end

function M.getHeatingPower(state)
    return connected(state) and M.selectedPower(state) or 0
end

local function elapsedScheduleHours(at, span)
    return math.floor(at / HOURS_PER_DAY) * span + math.min(at % HOURS_PER_DAY, span)
end

local function scheduleFraction(state, hours, now)
    if not state.timerEnabled or state.startHour == state.stopHour or not now then return 1 end
    local span = (state.stopHour - state.startHour) % HOURS_PER_DAY
    local finish = now / HOUR_MS - state.startHour
    return math.max(0, math.min(1, (elapsedScheduleHours(finish, span) - elapsedScheduleHours(finish - hours, span)) / hours))
end

function M.getLoadKW(self, hours)
    local state = self.adsWallHeater
    if not state or not hasSupply(state) then return 0 end
    if hours and hours > 0 then M.advanceSchedule() end
    local open = connected(state)
    if state.mode == 1 then
        local fan = ADS_Config.ROOM_PROBE.HEAT.FAN_KW[state.power] or 0
        if hours and hours > 0 and state.timerEnabled then
            return open and fan or 0, fan * scheduleFraction(state, hours, ADS_RoomProbe.gameTimeMs())
        end
        return open and fan or 0
    end
    local power, source = M.selectedPower(state), state.source
    local stage = source and source.stage
    if hours and hours > 0 and source and (stage or source.unreadKWh) then
        -- Sleep can cross thermostat stages and scheduled-off intervals in one
        -- generator tick. Keep the energy from stages replaced during that tick.
        ADS_RoomProbe.flushHeat(source.site)
        stage = source.stage
        local total = stage and stage.runHours or 0
        local kWh = (source.unreadKWh or 0) + power * (total - (source.meterHours or 0))
        source.unreadKWh = nil
        source.meterHours = total
        return open and stage and stage.on and power or 0, math.min(power, kWh / hours)
    elseif stage then
        return open and stage.on and power or 0
    end
    local load = open and state.working and power or 0
    if hours and hours > 0 and state.timerEnabled and state.roomIssue then
        local demand = not state.satisfied and power or 0
        return load, demand * scheduleFraction(state, hours, ADS_RoomProbe.gameTimeMs())
    end
    return load
end

function M.flushElectricity(self)
    local state = self.adsWallHeater
    local source = state and state.source
    -- Settle the live solver before changing which supply receives the energy.
    if self.isServer then
        M.advanceSchedule()
        if source and (source.stage or state.timerEnabled) then ADS_RoomProbe.flushHeat(source.site) end
    end
end

function M.resetGeneratorMeter(self)
    local source = self.adsWallHeater.source
    if source then
        source.unreadKWh = nil
        source.meterHours = source.stage and source.stage.runHours or 0
    end
end

function M.syncElectricLoad(self, at)
    if not self.isServer or not ADS_Electricity then return end
    local source = self.adsWallHeater.source
    if not source or not source.stage then ADS_Electricity.setLoad(self, M.getLoadKW(self), nil, at) end
end

local function queue(self)
    if M.instances[self] and self.isServer and not self.adsWallHeater.source and not self.adsWallHeater.waitingFor then
        pending[self] = true
    end
end

function M.hasPendingConnections()
    return next(pending) ~= nil
end

-- A busy building wakes just its own waiters. Never retry a whole-map
-- placement lookup each frame or block placement in another building.
function M.resume(site)
    for self in pairs(site.waiters) do
        self.adsWallHeater.waitingFor = nil
        queue(self)
    end
    site.waiters = nil
end

function M:onFinalizePlacement()
    if not self.adsWallHeater or self.adsWallHeater.power <= 0 or self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW then return end
    M.activate(self)
end

function M:onOwnerChanged()
    if not self.isServer or not M.instances[self] or not ADS_Electricity then return end
    M.flushElectricity(self)
    ADS_Electricity.ownerChanged(self)
end

local function trackSchedule(self)
    local state = self.adsWallHeater
    local timed = state.enabled and state.timerEnabled and state.startHour ~= state.stopHour
    if timed and not next(scheduled) then
        local now = ADS_RoomProbe.gameTimeMs()
        scheduleHour = now and math.floor(now / HOUR_MS)
    end
    scheduled[self] = timed or nil
    state.scheduleOpen = M.isInSchedule(state)
end

function M.activate(self)
    local state = self.adsWallHeater
    if self.isServer then M.advanceSchedule() end
    if self.isServer and not state.portable and not M.instances[self] and ADS_Electricity then
        ADS_Electricity.connect(self, nil)
    end
    M.instances[self] = true
    if self.isServer then trackSchedule(self) end
    if self.isServer and state.savedBays then M.restoring[self] = state.savedBays end
    if self.isServer and not state.portable and (state.enabled or state.savedBays) then
        -- All building collisions and animations must be ready before fitting.
        if g_currentMission.isMissionStarted then queue(self)
        else g_messageCenter:subscribeOneshot(MessageType.CURRENT_MISSION_START, queue, self) end
    end
    if state.working and self.isClient and not ADS_Utils.isHeadlessServer() then running[self] = true end
end

local function connect(self)
    local state = self.adsWallHeater
    if not state.savedBays and (not hasSupply(state) or state.mode == 1) then return end
    -- WallMount places local +Z into the selected side. Use the floor as
    -- the scanner datum, regardless of the authored control height.
    local x, y, z, outletY
    if state.portable then
        x, outletY, z = getWorldTranslation(state.outlet or self.rootNode)
        -- The portable model's origin is at its feet, including on an
        -- elevated slab. Test membership at the actual discharge height.
        local _, floor = getWorldTranslation(self.rootNode)
        y = floor
    else
        x, y, z = localToWorld(self.rootNode, 0, 0, ADS_Config.ROOM_PROBE.HEAT.FRONT_OFFSET_M)
        y = getTerrainHeightAtWorldPos(g_terrainNode, x, y, z)
    end
    local id, reason, waitingFor = ADS_RoomHeating.install(x, y, z, state.power, self, outletY)
    if not waitingFor then M.restoring[self] = nil end
    if not id then
        if waitingFor then
            state.waitingFor = waitingFor
            waitingFor.waiters = waitingFor.waiters or {}
            waitingFor.waiters[self] = true
            if waitingFor.status ~= "scanning" and waitingFor.status ~= "moving" then
                M.useOutdoorAir(self)
            end
        else
            M.useOutdoorAir(self, reason)
            print("ADS room heater: " .. reason)
        end
    end
end

local function click(self)
    if self.isClient and not ADS_Utils.isHeadlessServer() and ADS_Audio then
        local state = self.adsWallHeater
        ADS_Audio.playAt(state.enabled and "world.heater.on" or "world.heater.off", state.switch)
    end
end

-- The sound manager handles the loop, fades and attenuation. Only load
-- the selected size on first approach and reuse it across thermostat cycles.
local function startBlower(self, state)
    if not state.soundId or not ADS_Audio then return end
    if not self.adsAudio then
        self.adsAudioToolKind = state.soundId
        ADS_Audio.loadToolSamples(self)
    end
    state.playing = ADS_Audio.play(self, state.soundId)
    if not state.playing then state.soundId = nil end -- Avoid retrying a missing asset every frame.
end

local function stopBlower(self, state)
    if state.playing then
        ADS_Audio.stop(self, state.soundId)
        state.playing = false
    end
end

local function markDirty(self, flag)
    if self.adsWallHeater.portable and self.raiseActive then self:raiseActive() end
    self:raiseDirtyFlags(flag)
end

local function setWorking(self, working)
    local state = self.adsWallHeater
    if state.working == working then return end
    state.working = working
    if M.instances[self] and self.isClient and not ADS_Utils.isHeadlessServer() then
        running[self] = working or nil
        if not working then stopBlower(self, state) end
    end
    if self.isServer then markDirty(self, state.flag) end
end

-- ==========================================================
--                SERVER CONTROLS AND SUPPLY
-- ==========================================================

function M.callsForHeat(air, target, wasRunning)
    if wasRunning then return air < target end
    return air <= target - ADS_Config.ROOM_PROBE.HEAT.HYSTERESIS_C
end

local function updateFan(self, air, stage, at)
    local state = self.adsWallHeater
    if not connected(state) then
        setWorking(self, false)
    elseif state.mode == 1 then
        setWorking(self, true)
    elseif air then
        local on = M.callsForHeat(air, state.target, not state.satisfied)
        if stage then on = stage.on end
        state.satisfied = not on
        setWorking(self, on)
    end
    M.syncElectricLoad(self, at)
end

local function setRoomIssue(self, issue)
    local state = self.adsWallHeater
    if state.roomIssue == issue then return end
    outdoors[self] = issue and connected(state) or nil
    state.roomIssue = issue
    if M.instances[self] then markDirty(self, state.flag) end
end

function M.useOutdoorAir(self, reason)
    local state = self.adsWallHeater
    if not hasSupply(state) or state.mode == 1 then return end
    state.temperature, state.output = nil, 0
    setRoomIssue(self, reason and reason == ADS_RoomHeating.ROOM_LIMIT and ROOM_LIMIT or NO_ROOM)
    updateFan(self, ADS_Thermal.getEnvironmentTemperature())
end

local function retry(self)
    local state = self.adsWallHeater
    local site = state.source and state.source.site or state.waitingFor
    if site then
        -- An incomplete shell with moving gates keeps its existing tracker.
        -- Reuse the gate refit path so all its appliances share one scan.
        if site.status ~= "scanning" and site.status ~= "moving" then site.status = "moving" end
    else
        queue(self)
    end
end

-- Placement and removal occur before the next physics update. Only enqueue
-- work here, even when a whole row of heaters is waiting for one building.
local function onBuildingChanged(system, building)
    if not next(outdoors) or not g_server or not g_currentMission or not g_currentMission.isMissionStarted
            or not building or building.adsWallHeater or building.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW
            or not building.rootNode or building.rootNode == 0 or not entityExists(building.rootNode) then return end
    local x, _, z = getWorldTranslation(building.rootNode)
    local reach = 2 * ADS_Config.ROOM_PROBE.MAX_DISTANCE
    for unit in pairs(outdoors) do
        local ux, _, uz = getWorldTranslation(unit.rootNode)
        if math.abs(x - ux) <= reach and math.abs(z - uz) <= reach then retry(unit) end
    end
end

if PlaceableSystem and Utils and Utils.appendedFunction then
    PlaceableSystem.addPlaceable = Utils.appendedFunction(PlaceableSystem.addPlaceable, onBuildingChanged)
    PlaceableSystem.removePlaceable = Utils.appendedFunction(PlaceableSystem.removePlaceable, onBuildingChanged)
end

local function refreshPower(self, reactivated, at)
    local state = self.adsWallHeater
    local kw = M.getHeatingPower(state)
    local mayHeat = hasSupply(state) and state.mode ~= 1
    state.output = 0
    if not mayHeat then setRoomIssue(self, nil) end
    if state.source then
        ADS_RoomHeating.setPower(state.source.id, kw, self, at)
    elseif not state.roomIssue and (mayHeat or state.savedBays) then
        queue(self)
    end
    local source = state.source
    if reactivated and kw > 0 and (state.waitingFor or (source and not source.zone)) then retry(self) end
    outdoors[self] = state.roomIssue and connected(state) or nil
    local air = source and source.zone and source.zone.temperature
    if not air and (state.portable or outdoors[self]) and connected(state) then air = ADS_Thermal.getEnvironmentTemperature() end
    updateFan(self, air, source and source.stage, at)
end

local function applyScheduleHour(hour, at)
    for self in pairs(scheduled) do
        local state = self.adsWallHeater
        local open = withinHours(state, hour)
        if state.scheduleOpen ~= open then
            state.scheduleOpen = open
            refreshPower(self, false, at)
        end
    end
end

function M.advanceSchedule(now)
    if not next(scheduled) then return end
    now = now or ADS_RoomProbe.gameTimeMs()
    if not now then return end
    local hour = math.floor(now / HOUR_MS)
    local previous = scheduleHour
    if previous == hour then return end
    scheduleHour = hour
    if previous and hour > previous then
        -- Reuse the solver and meter at each boundary. Sleep may present
        -- both ends of a heating interval in a single mission update.
        for boundary = previous + 1, hour do applyScheduleHour(boundary, boundary * HOUR_MS) end
    else
        applyScheduleHour(hour, now)
    end
end

local function cancelPending(self)
    pending[self] = nil
    local state = self.adsWallHeater
    if self.isServer then setRoomIssue(self, nil) end
    if state.waitingFor then
        state.waitingFor.waiters[self] = nil
        state.waitingFor = nil
    end
end

function M.setSupply(self, supplied, moved)
    if not self.isServer or not M.instances[self] then return end
    M.advanceSchedule()
    local state = self.adsWallHeater
    if moved then
        cancelPending(self)
        if state.source then ADS_RoomHeating.remove(state.source.id, self) end
        state.temperature, state.satisfied, state.output = nil, false, 0
        state.snapshot = nil
        setWorking(self, false)
    end
    if state.supplied == supplied and not moved and not state.savedBays then return end
    if supplied and not state.supplied then M.resetGeneratorMeter(self) end
    state.supplied = supplied
    if not supplied then cancelPending(self) end
    if moved then M.syncElectricLoad(self) else refreshPower(self, supplied) end
end

local function change(self, key, value)
    if not self or not self.isServer or not M.instances[self] then return false end
    local state = self.adsWallHeater
    if state.external and key ~= "mode" then return false end
    if state[key] == value then return false end
    M.advanceSchedule()
    local reactivated = not state.enabled or state.mode == 1
    local timerControl = key == "timerEnabled" or key == "startHour" or key == "stopHour"
    local wasOpen = state.scheduleOpen
    state[key] = value
    if timerControl or key == "enabled" then trackSchedule(self) end
    if state.portable and key == "enabled" then ADS_PortableHeater.refresh(self) end
    if not timerControl or state.scheduleOpen ~= wasOpen then
        state.satisfied = false
        refreshPower(self, reactivated)
    end
    markDirty(self, state.flag)
    click(self)
    return true
end

function M.setEnabled(self, enabled)
    return type(enabled) == "boolean" and change(self, "enabled", enabled)
end

function M.setMode(self, mode)
    return (mode == 1 or mode == 2 or mode == 3) and change(self, "mode", mode)
end

local function validTarget(value)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    return type(value) == "number" and value >= cfg.TARGET_MIN_C and value <= cfg.TARGET_MAX_C
        and (value - cfg.TARGET_MIN_C) % cfg.TARGET_STEP_C == 0
end

function M.setTarget(self, value)
    return validTarget(value) and change(self, "target", value)
end

local function validHour(value)
    return type(value) == "number" and value >= 0 and value < HOURS_PER_DAY and value % 1 == 0
end

function M.setTimerEnabled(self, enabled)
    return type(enabled) == "boolean" and change(self, "timerEnabled", enabled)
end

function M.setStartHour(self, value)
    return validHour(value) and change(self, "startHour", value)
end

function M.setStopHour(self, value)
    return validHour(value) and change(self, "stopHour", value)
end

-- ==========================================================
--                  EXTERNAL THERMOSTATS
-- ==========================================================

-- Both wall placeables and portable vehicles register here after placement.
function M.getHeaters()
    return next, M.instances, nil
end

local function isLiveHeater(unit)
    return M.instances[unit] and not unit.isDeleted and not unit.isDeleting and not unit.markedForDeletion
end

function M.getHeaterInfo(unit, out)
    if not isLiveHeater(unit) then return nil end
    local state = unit.adsWallHeater
    out = out or {}
    out.controlNode, out.portable, out.mode = state.switch, state.portable, state.mode
    out.enabled, out.working, out.targetC = state.enabled, state.working, state.target
    out.external = state.external == true
    out.room = state.source and state.source.zone
    return out
end

-- The zone is an opaque identity for comparing sensor and heater locations.
function M.getRoomTemperature(x, y, z)
    if not g_server or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number"
        or not (math.abs(x) + math.abs(y) + math.abs(z) < math.huge) then return nil end
    local zone, _, pending = ADS_RoomHeating.findThermometerZone(x, y, z)
    if zone then return zone.temperature, zone, false end
    if pending then return nil, nil, true end
    return ADS_Thermal.getEnvironmentTemperature(), nil, false
end

-- GIANTS objects can disappear without a disconnect request (e.g. sale).
-- A plain Lua controller must explicitly release its units.
local function onControllerDeleted(listener, controller)
    local unit = listener.unit
    if unit.adsWallHeater.controllerListener == listener then
        unit.adsWallHeater.controllerListener = nil
        M.releaseExternalControl(unit, controller)
    end
end

local function detachController(state)
    if state.controllerListener then
        state.controller:removeDeleteListener(state.controllerListener)
        state.controllerListener = nil
    end
    state.controller = nil
end

local function applyThermostat(unit, controller, enabled, target)
    local state = unit.adsWallHeater
    M.advanceSchedule()
    local switched = state.enabled ~= enabled
    local reactivated = not state.enabled or state.mode == 1
    if controller then
        if not state.external then
            state.manualTarget, state.manualTimer = state.target, state.timerEnabled
            if type(controller.addDeleteListener) == "function" and type(controller.removeDeleteListener) == "function" then
                state.controllerListener = {unit = unit, onDeleteObject = onControllerDeleted}
                controller:addDeleteListener(state.controllerListener)
            end
        end
        state.timerEnabled = false
    else
        detachController(state)
        target, state.timerEnabled = state.manualTarget, state.manualTimer
        state.manualTarget, state.manualTimer = nil, nil
    end
    state.controller, state.external = controller, controller ~= nil
    state.enabled, state.target, state.satisfied = enabled, target, false
    trackSchedule(unit)
    if switched and state.portable then ADS_PortableHeater.refresh(unit) end
    refreshPower(unit, reactivated)
    markDirty(unit, state.flag)
    if switched then click(unit) end
    return true
end

-- First successful call claims the unit. Repeating a demand is a cheap no-op.
function M.setExternalControl(unit, controller, enabled, target)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    if not isLiveHeater(unit) or not unit.isServer or type(controller) ~= "table"
        or controller.isDeleted or controller.isDeleting or controller.markedForDeletion
        or type(enabled) ~= "boolean" or type(target) ~= "number"
        or target < cfg.TARGET_MIN_C or target > cfg.TARGET_MAX_C or target % 1 ~= 0 then return false end
    local state = unit.adsWallHeater
    if state.controller then
        if not rawequal(state.controller, controller) then return false end
        if state.enabled == enabled and state.target == target then return true end
    end
    return applyThermostat(unit, controller, enabled, target)
end

function M.releaseExternalControl(unit, controller)
    if not isLiveHeater(unit) or not unit.isServer or type(controller) ~= "table"
        or not rawequal(unit.adsWallHeater.controller, controller) then return false end
    return applyThermostat(unit, nil, false)
end

-- ==========================================================
--                  SOURCE AND UNIT LIFECYCLE
-- ==========================================================

function M.releaseSource(self)
    local state = self.adsWallHeater
    local site = state.source and state.source.site
    state.source, state.temperature, state.output = nil, nil, 0
    if hasSupply(state) and state.mode ~= 1 and site and site.invalid then
        M.useOutdoorAir(self)
        -- Demolition and replacement may both precede this update.
        local building = site.building
        if building and (building.isDeleting or building.isDeleted or not building.rootNode) then queue(self) end
    else
        setRoomIssue(self, nil)
        setWorking(self, connected(state) and state.mode == 1)
        M.syncElectricLoad(self)
    end
    state.snapshot = nil
end

function M:onDelete()
    M.restoring[self] = nil
    if not M.instances[self] then return end
    if self.isServer then M.advanceSchedule() end
    scheduled[self] = nil
    M.instances[self], pending[self], running[self] = nil, nil, nil
    if self.isServer and g_messageCenter then g_messageCenter:unsubscribe(MessageType.CURRENT_MISSION_START, self) end
    local state = self.adsWallHeater
    detachController(state)
    if self.adsAudio then
        stopBlower(self, state)
        ADS_Audio.releaseToolSamples(self)
    end
    cancelPending(self)
    if state.source then ADS_RoomHeating.remove(state.source.id, self) end
    if self.isServer and ADS_Electricity then
        if state.portable then ADS_Electricity.setLoad(self, 0) else ADS_Electricity.disconnect(self) end
    end
end

function M.update(dt)
    M.advanceSchedule()
    if ADS_PortableHeater then ADS_PortableHeater.update(dt) end
    if next(outdoors) then
        outdoorMs = outdoorMs + dt
        local interval = ADS_Config.ROOM_PROBE.HEAT.SYNC_MS
        if outdoorMs >= interval then
            outdoorMs = outdoorMs % interval
            local air = ADS_Thermal.getEnvironmentTemperature()
            for unit in pairs(outdoors) do updateFan(unit, air) end
        end
    end
    -- At most one new appliance searches for its building in a frame.
    local ready = next(pending)
    if ready then
        pending[ready] = nil
        if ready.adsWallHeater.mode == 1 then updateFan(ready) end
        connect(ready)
    end
    if not next(running) then return end
    local camera = g_cameraManager and g_cameraManager:getActiveCamera()
    if not camera or camera == 0 then return end
    local x, y, z = getWorldTranslation(camera)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    -- Only visible moving parts need a per-frame angle. Preserve the
    -- authored tilt; the impellers spin about their local Z axes.
    for self in pairs(running) do
        local state = self.adsWallHeater
        local px, py, pz = getWorldTranslation(self.rootNode)
        if (px-x)^2 + (py-y)^2 + (pz-z)^2 <= cfg.FAN_DISTANCE_M^2 then
            if not state.playing and state.soundId then startBlower(self, state) end
            state.angle = ((state.angle or 0) + dt * cfg.FAN_RPM * math.pi / 30000) % (2 * math.pi)
            if state.fan then
                if not state.tilt then state.tilt = getRotation(state.fan) end
                setRotation(state.fan, state.tilt, 0, state.angle)
            end
            if state.secondFan then setRotation(state.secondFan, 0, 0, state.angle) end
        elseif state.playing then
            stopBlower(self, state)
        end
    end
end

-- ==========================================================
--                         SAVEGAME
-- ==========================================================

local function saveBay(xmlFile, key, i, record)
    local path = string.format("%s.bay(%d)", key, i-1)
    xmlFile:setValue(path .. "#x", record.x)
    xmlFile:setValue(path .. "#y", record.y)
    xmlFile:setValue(path .. "#z", record.z)
    xmlFile:setValue(path .. "#temperature", record.temperature)
end

function M:saveToXMLFile(xmlFile, key)
    if not self.isServer then return end
    local state = self.adsWallHeater
    xmlFile:setValue(key .. "#enabled", state.enabled and not state.external)
    xmlFile:setValue(key .. "#mode", state.mode)
    xmlFile:setValue(key .. "#target", state.manualTarget or state.target)
    xmlFile:setValue(key .. "#timerEnabled", state.manualTimer or state.timerEnabled)
    xmlFile:setValue(key .. "#startHour", state.startHour)
    xmlFile:setValue(key .. "#stopHour", state.stopHour)
    local site = state.source and state.source.site
    if site then ADS_RoomProbe.flushHeat(site) end
    local satisfied = state.satisfied
    if state.source and state.source.stage then satisfied = not state.source.stage.on end
    xmlFile:setValue(key .. "#satisfied", satisfied and not state.external)
    local index = 0
    local waiting = state.savedBays
    if site and site.heat.carrier == self then
        for _, zone in ipairs(site.heat.zones) do
            index = index + 1
            saveBay(xmlFile, key, index, zone)
        end
        waiting = site.savedBays
    end
    if waiting then
        for _, record in ipairs(waiting) do
            index = index + 1
            saveBay(xmlFile, key, index, record)
        end
    end
end

function M:loadFromXMLFile(xmlFile, key, reset)
    if not self.isServer or reset then return end
    local state = self.adsWallHeater
    state.enabled = xmlFile:getValue(key .. "#enabled", false)
    local mode = xmlFile:getValue(key .. "#mode", 3)
    state.mode = (mode == 1 or mode == 2) and mode or 3
    local target = xmlFile:getValue(key .. "#target")
    state.target = validTarget(target) and target or ADS_Config.ROOM_PROBE.HEAT.TARGET_C
    local start, stop = xmlFile:getValue(key .. "#startHour"), xmlFile:getValue(key .. "#stopHour")
    state.timerEnabled = xmlFile:getValue(key .. "#timerEnabled", false)
    state.startHour = validHour(start) and start or ADS_Config.ROOM_PROBE.HEAT.TIMER_START_HOUR
    state.stopHour = validHour(stop) and stop or ADS_Config.ROOM_PROBE.HEAT.TIMER_STOP_HOUR
    state.satisfied = xmlFile:getValue(key .. "#satisfied", false)
    for i = 0, ADS_Config.ROOM_PROBE.MAX_ROOMS - 1 do
        local path = string.format("%s.bay(%d)", key, i)
        local t = xmlFile:getValue(path .. "#temperature")
        if t == nil then break end
        local x, y, z = xmlFile:getValue(path .. "#x"), xmlFile:getValue(path .. "#y"), xmlFile:getValue(path .. "#z")
        if t >= -80 and t <= 80 and x and y and z and math.abs(x)+math.abs(y)+math.abs(z) < math.huge then
            state.savedBays = state.savedBays or {}
            table.insert(state.savedBays, {x=x, y=y, z=z, temperature=t})
        end
    end
end

-- ==========================================================
--                   SERVER AND REPLICATION
-- ==========================================================

-- One published copy per building. Only a change visible on the wire
-- advances the reading number. The displayed clock advances locally.
local function quantize(value)
    return math.floor((value + 80) * 10 + 0.5)
end

-- totalPower can replace the stages between a control event and publish,
-- even when the event belongs to another appliance. Copy only wire fields
-- on layout changes and reuse the copy for subsequent temperature samples.
local function publishLayout(state, heat)
    -- Requests identify a position, not a particular heater. Never reuse
    -- the previous layout when a different unit takes over the same site.
    layoutRevision = layoutRevision % 16777215 + 1
    local snapshot = {revision = layoutRevision, reading = 0, live = true, speed = 1, forecastDirty = true,
        power = heat.power, output = 0, zones = {}, links = {}}
    for i, zone in ipairs(heat.zones) do
        local copy = {id = i, x = zone.x, y = zone.y, z = zone.z, area = zone.area,
            capacity = zone.capacity, loss = zone.loss, power = zone.power, output = 0,
            connected = zone.connected, ventilated = zone.ventilated}
        if zone.stages then
            copy.stages = {}
            for j, stage in ipairs(zone.stages) do
                copy.stages[j] = {target = stage.target, power = stage.power}
            end
        end
        snapshot.zones[i] = copy
    end
    for i, link in ipairs(heat.links) do
        snapshot.links[i] = {a = snapshot.zones[link.a.id], b = snapshot.zones[link.b.id], k = link.k}
    end
    state.snapshot = snapshot
end

function M.publish(site, dt)
    local heat = site.heat
    local ready = site.jobs ~= nil and (site.status == "open" or site.status == "closed")
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    heat.syncMs = (heat.syncMs or 0) + dt
    local changed = heat.layoutChanged or ready ~= heat.published
    if not changed and heat.syncMs < cfg.SYNC_MS then return end
    heat.syncMs = heat.syncMs % cfg.SYNC_MS
    heat.layoutChanged, heat.published = false, ready
    for _, source in ipairs(heat.sources) do
        local owner, zone = source.owner, source.zone
        if owner then
            local state = owner.adsWallHeater
            state.temperature = zone and zone.temperature
            -- Share delivered power before room losses among units on the same stage.
            local heating = ready and zone and source.power > 0
            local stage = source.stage
            local group = stage or zone
            state.output = heating and group.output * source.power / group.power or 0
            if zone then
                setRoomIssue(owner, nil)
            elseif site.status ~= "scanning" and site.status ~= "moving" and state.roomIssue ~= NO_ROOM then
                M.useOutdoorAir(owner)
            end
            if not state.roomIssue then updateFan(owner, state.temperature or heat.outside, stage) end
        end
    end
    local state = heat.carrier.adsWallHeater
    if not ready then
        state.snapshot = nil
        return
    end
    if changed or not state.snapshot then
        publishLayout(state, heat)
        changed = true
    end
    local snapshot = state.snapshot
    snapshot.seconds, snapshot.outside = heat.seconds, heat.outside
    local outside = quantize(heat.outside)
    local dirty = snapshot.lastOutside ~= outside
    snapshot.lastOutside = outside
    for i, zone in ipairs(heat.zones) do
        local copy = snapshot.zones[i]
        copy.temperature = zone.temperature
        local t = quantize(zone.temperature)
        dirty = dirty or copy.lastSent ~= t
        copy.lastSent = t
        if zone.stages then
            for j, stage in ipairs(zone.stages) do
                dirty = dirty or copy.stages[j].on ~= stage.on
                copy.stages[j].on = stage.on
            end
        end
    end
    if changed or dirty then snapshot.reading = (snapshot.reading + 1) % 65536 end
end

-- Six native dial positions fit the original count. Seven is an escape
-- for rooms with up to 26 different whole-degree setpoints.
local function writeStageCount(streamId, zone)
    local count = zone.stages and #zone.stages or 0
    streamWriteUIntN(streamId, math.min(count, 7), 3)
    if count >= 7 then streamWriteUIntN(streamId, count, 5) end
end

local function readStageCount(streamId)
    local count = streamReadUIntN(streamId, 3)
    if count == 7 then return streamReadUIntN(streamId, 5) end
    return count
end

local function writeLayout(streamId, heat)
    for _, zone in ipairs(heat.zones) do
        streamWriteFloat32(streamId, zone.x)
        streamWriteFloat32(streamId, zone.y)
        streamWriteFloat32(streamId, zone.z)
        streamWriteFloat32(streamId, zone.area)
        streamWriteFloat32(streamId, zone.capacity)
        streamWriteFloat32(streamId, zone.loss)
        streamWriteFloat32(streamId, zone.power)
        writeStageCount(streamId, zone)
        if zone.stages then
            for _, stage in ipairs(zone.stages) do
                streamWriteUIntN(streamId, stage.target, 5)
                streamWriteFloat32(streamId, stage.power)
            end
        end
        streamWriteBool(streamId, zone.connected)
        streamWriteBool(streamId, zone.ventilated)
    end
    streamWriteUIntN(streamId, #heat.links, 5)
    for _, link in ipairs(heat.links) do
        streamWriteUIntN(streamId, link.a.id - 1, 3)
        streamWriteUIntN(streamId, link.b.id - 1, 3)
        streamWriteFloat32(streamId, link.k)
    end
end

local function readLayout(streamId, count)
    local heat = {live = true, speed = 1, power = 0, output = 0, zones = {}, links = {}}
    for i = 1, count do
        local zone = {id = i, output = 0}
        zone.x, zone.y, zone.z = streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId)
        zone.area, zone.capacity, zone.loss = streamReadFloat32(streamId), streamReadFloat32(streamId), streamReadFloat32(streamId)
        zone.power = streamReadFloat32(streamId)
        for j = 1, readStageCount(streamId) do
            zone.stages = zone.stages or {}
            zone.stages[j] = {target = streamReadUIntN(streamId, 5), power = streamReadFloat32(streamId)}
        end
        zone.connected, zone.ventilated = streamReadBool(streamId), streamReadBool(streamId)
        heat.zones[i], heat.power = zone, heat.power + zone.power
    end
    for i = 1, streamReadUIntN(streamId, 5) do
        local a, b = streamReadUIntN(streamId, 3) + 1, streamReadUIntN(streamId, 3) + 1
        heat.links[i] = {a = heat.zones[a], b = heat.zones[b], k = streamReadFloat32(streamId)}
    end
    return heat
end

function M.writeSnapshot(streamId, heat, layout)
    streamWriteUIntN(streamId, #heat.zones, 4)
    if layout then writeLayout(streamId, heat) end
    streamWriteFloat32(streamId, heat.seconds)
    streamWriteUIntN(streamId, quantize(heat.outside), 11)
    for _, zone in ipairs(heat.zones) do
        streamWriteUIntN(streamId, quantize(zone.temperature), 11)
        if not layout then writeStageCount(streamId, zone) end
        if zone.stages then
            for _, stage in ipairs(zone.stages) do streamWriteBool(streamId, stage.on) end
        end
    end
end

-- Always drain the exact payload described by this packet. A stale layout
-- can have the same counts but different thermostat targets or bay order.
function M.readSnapshot(streamId, heat, layout, revision)
    local count = streamReadUIntN(streamId, 4)
    if layout then
        heat = readLayout(streamId, count)
        heat.revision = revision
    elseif not heat or heat.revision ~= revision or #heat.zones ~= count then
        heat = nil
    end
    local seconds = streamReadFloat32(streamId)
    local outside = streamReadUIntN(streamId, 11) / 10 - 80
    for i = 1, count do
        local temperature = streamReadUIntN(streamId, 11) / 10 - 80
        local zone = heat and heat.zones[i]
        local stages = zone and zone.stages
        local expected = stages and #stages or 0
        local n = layout and expected or readStageCount(streamId)
        if n ~= expected then heat = nil end
        if heat then zone.temperature = temperature end
        for j = 1, n do
            local on = streamReadBool(streamId)
            if heat then
                if stages[j].on ~= on then heat.forecastDirty = true end
                stages[j].on = on
            end
        end
    end
    if heat then
        heat.seconds, heat.lastGameMs = seconds, ADS_RoomProbe.gameTimeMs()
        if heat.outside ~= outside then heat.forecastDirty = true end
        heat.outside, heat.dirty = outside, true
    end
    return heat
end

local function writeState(self, streamId)
    local state = self.adsWallHeater
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    streamWriteBool(streamId, state.enabled)
    streamWriteUIntN(streamId, state.mode or 3, 2)
    -- Targets are 5, 10, ... 30 C. The two unused codes immediately
    -- below each target carry its room issue without shifting the stream.
    local offset = state.roomIssue == NO_ROOM and 1 or state.roomIssue == ROOM_LIMIT and 2 or 0
    -- Codes 0..2 are unused by the dial. While locked the daily timer
    -- is inactive, so its start field carries the exact target at no extra cost.
    streamWriteUIntN(streamId, state.external and offset or (state.target or cfg.TARGET_C) - offset, 5)
    streamWriteBool(streamId, state.working)
    streamWriteBool(streamId, state.timerEnabled == true)
    streamWriteUIntN(streamId, state.external and state.target or state.startHour or cfg.TIMER_START_HOUR, 5)
    streamWriteUIntN(streamId, state.stopHour or cfg.TIMER_STOP_HOUR, 5)
    streamWriteBool(streamId, false) -- preserve the original snapshot presence bit
end

local function readState(self, streamId, layout, initial)
    local state = self.adsWallHeater
    local old, mode, target, external = state.enabled, state.mode, state.target, state.external
    local timerEnabled, startHour, stopHour = state.timerEnabled, state.startHour, state.stopHour
    state.enabled = streamReadBool(streamId)
    state.mode = streamReadUIntN(streamId, 2)
    local code = streamReadUIntN(streamId, 5)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    state.external = code <= 2
    local offset = state.external and code or (cfg.TARGET_MIN_C - code) % cfg.TARGET_STEP_C
    state.target = code + offset
    state.roomIssue = offset == 1 and NO_ROOM or offset == 2 and ROOM_LIMIT or nil
    setWorking(self, streamReadBool(streamId))
    state.timerEnabled = streamReadBool(streamId)
    state.startHour, state.stopHour = streamReadUIntN(streamId, 5), streamReadUIntN(streamId, 5)
    if state.external then
        state.target, state.startHour = state.startHour, cfg.TIMER_START_HOUR
    end
    local manualChange = not external and not state.external and (target ~= state.target
        or timerEnabled ~= state.timerEnabled or startHour ~= state.startHour or stopHour ~= state.stopHour)
    if not initial and (old ~= state.enabled or mode ~= state.mode or manualChange) then click(self) end
    if streamReadBool(streamId) then
        -- Drain an older sender's inline snapshot without retaining it.
        M.readSnapshot(streamId, nil, layout, streamReadUIntN(streamId, 16))
    end
end

function M:onWriteStream(streamId)
    writeState(self, streamId)
end

function M:onReadStream(streamId)
    readState(self, streamId, true, true)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local state = self.adsWallHeater
    if streamWriteBool(streamId, bit32.btest(dirtyMask, state.flag)) then
        streamWriteBool(streamId, false) -- original layout flag
        writeState(self, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        readState(self, streamId, streamReadBool(streamId), false)
    end
end
