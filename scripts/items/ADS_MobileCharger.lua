-- ==========================================================
--  ADS_MobileCharger: display, lamps and leads of the mobile charger
--  (objects/mobileCharger/mobileCharger.xml).
--
--  * Display: three 7-segment digits (one shape per digit and value),
--    a decimal point, unit lamps A / % / V and a five-segment SOC bar.
--    LEDs: PWR, CHG, FULL, BOOST.
--      idle (player at the charger or leads out): PWR, source voltage
--      charging: CHG blinks, the display alternates charge current (A) and
--                battery charge (%), the SOC bar fills with a running
--                segment
--      full: FULL, 100 %, the bar is full
--      starter cranking: BOOST, the starter current
--    Asleep (all dark, no updates) when nobody uses it.
--  * Leads: while the clamps are out of the pocket, two cables run from the
--    cable glands (cableOutletPos / cableOutletNeg) to the clamps in the
--    player's hand (ADS_Cables adaptive curves); the short stored leads in the pocket
--    (chargerLeads) are hidden meanwhile. While connected the cables end
--    just below the centre of the vehicle's underbody. Every client probes
--    the chassis once per connection, independently of the player's aim.
--    A short straight lead follows each gland's outward axis before the
--    flexible rope begins, keeping the exit clear of the case.
--    Visible length follows a smooth floor-reaching curve without spring
--    simulation; excess cable stays at the charger instead of piling up.
--    Returning the clamps removes the extended leads and restores the
--    stored set; ADS_HandTools ends the electrical connection on the server.
--  * Presentation only: every client derives it from the holder and jumper
--    cable states the game and ADS already synchronise, and from the battery
--    values ADS streams. Nothing is saved or sent.
-- ==========================================================

ADS_MobileCharger = {}

local SPEC = "spec_" .. g_currentModName .. ".adsMobileCharger"
local HAND_TOOL_SPEC = "spec_" .. g_currentModName .. ".adsHandTools"
local DIGITS = 3
local LEDS = { "ledPwr", "ledChg", "ledFull", "ledBoost" }
local UNITS = { A = "unitA", PERCENT = "unitPercent", V = "unitV" }

local function config()
    return ADS_Config.HAND_TOOLS.MOBILE_CHARGER
end

local function findNodeByName(node, name)
    if node == nil or node == 0 then
        return nil
    end
    if getName(node) == name then
        return node
    end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findNodeByName(getChildAt(node, i), name)
        if found ~= nil then
            return found
        end
    end
    return nil
end

local function findInVehicle(vehicle, name)
    for _, component in ipairs(vehicle.components or {}) do
        local node = findNodeByName(component.node, name)
        if node ~= nil then
            return node
        end
    end
    return nil
end

function ADS_MobileCharger.prerequisitesPresent(specializations)
    return true
end

function ADS_MobileCharger.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_MobileCharger)
end

function ADS_MobileCharger:onLoad(savegame)
    local spec = self[SPEC]
    spec.digits = {}
    for i = 1, DIGITS do
        spec.digits[i] = {}
        for v = 0, 9 do
            spec.digits[i][v] = findInVehicle(self, string.format("digit%d_%d", i, v))
        end
    end
    spec.decimalPoint = findInVehicle(self, "decimalPoint")
    spec.units = {}
    for key, name in pairs(UNITS) do
        spec.units[key] = findInVehicle(self, name)
    end
    spec.bar = {}
    for i = 1, 5 do
        spec.bar[i] = findInVehicle(self, "bar" .. i)
    end
    spec.leds = {}
    for _, name in ipairs(LEDS) do
        spec.leds[name] = findInVehicle(self, name)
    end
    spec.storedLeads = findInVehicle(self, "chargerLeads")
    spec.outlets = { pos = findInVehicle(self, "cableOutletPos"), neg = findInVehicle(self, "cableOutletNeg") }

    -- Everything that can light up starts dark.
    spec.shown = {}
    spec.isAwake = true
    spec.timer = 0
    spec.refreshTimer = 0
    spec.cables = nil
    spec.clipPoint = nil
    ADS_MobileCharger.sleep(self)
end

function ADS_MobileCharger:onLoadFinished(savegame)
    self:raiseActive()
end

function ADS_MobileCharger:onDelete()
    ADS_MobileCharger.removeCables(self)
end

-- ----------------------------------------------------------
--                    DISPLAY PRIMITIVES
-- ----------------------------------------------------------

local function show(spec, node, visible)
    if node ~= nil and spec.shown[node] ~= visible then
        setVisibility(node, visible)
        spec.shown[node] = visible
    end
end

--- Writes up to three characters; text is right aligned, "." after a digit
--- lights the decimal point (only after the second digit exists).
local function setDisplay(spec, text)
    local chars = {}
    local point = false
    for c in string.gmatch(text or "", ".") do
        if c == "." then
            point = #chars == 2
        else
            chars[#chars + 1] = c
        end
    end
    while #chars > DIGITS do
        table.remove(chars, 1)
    end
    local offset = DIGITS - #chars
    for i = 1, DIGITS do
        local value = tonumber(chars[i - offset] or "")
        for v = 0, 9 do
            show(spec, spec.digits[i][v], value == v)
        end
    end
    show(spec, spec.decimalPoint, point and #chars == DIGITS)
end

local function setUnit(spec, unit)
    for key, node in pairs(spec.units) do
        show(spec, node, key == unit)
    end
end

local function setBar(spec, lit, runner)
    for i = 1, 5 do
        show(spec, spec.bar[i], i <= lit or i == runner)
    end
end

local function setLeds(spec, states)
    for _, name in ipairs(LEDS) do
        show(spec, spec.leds[name], states[name] == true)
    end
end

function ADS_MobileCharger.sleep(vehicle)
    local spec = vehicle[SPEC]
    if not spec.isAwake then
        return
    end
    setDisplay(spec, "")
    setUnit(spec, nil)
    setBar(spec, 0, nil)
    setLeds(spec, {})
    spec.isAwake = false
end

-- ----------------------------------------------------------
--                    STATE OF THE LEADS
-- ----------------------------------------------------------

local function getHolder(vehicle)
    local holders = vehicle.spec_handToolHolders ~= nil and vehicle.spec_handToolHolders.handToolHolders or nil
    return holders ~= nil and holders[1] or nil
end

local function getToolSpec(tool)
    return tool ~= nil and tool[HAND_TOOL_SPEC] or nil
end

--- The spawned jumper cables when they are out of the pocket, else nil.
local function getCablesOut(vehicle)
    local holder = getHolder(vehicle)
    if holder == nil or not holder:getSpawnsHandTool() then
        return nil, holder
    end
    local tool = holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted or holder:getHandTool() ~= nil then
        return nil, holder
    end
    return tool, holder
end

-- ----------------------------------------------------------
--                    CABLES (ropes)
-- ----------------------------------------------------------

local function getRootNode(object)
    if object == nil then
        return nil
    end
    if object.rootNode ~= nil then
        return object.rootNode
    end
    return object.components ~= nil and object.components[1] ~= nil and object.components[1].node or nil
end

function ADS_MobileCharger.removeCables(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or spec.cables == nil then
        return
    end
    for _, cable in pairs(spec.cables.ropes) do
        ADS_Cables.deleteCable(cable)
    end
    spec.cables = nil
end

local function getFallbackClipPoint(vehicle)
    local size = vehicle.size or {}
    return tonumber(size.widthOffset) or 0,
        (tonumber(size.heightOffset) or 0) + config().FALLBACK_CLIP_HEIGHT,
        tonumber(size.lengthOffset) or 0
end

--- Clamp end of one lead: the clamp in the hand, or the clip point on the
--- connected vehicle.
local function makeEndGetter(vehicle, tool, clampName, side)
    local spec = vehicle[SPEC]
    local cfg = config()
    local clamp = findNodeByName(getRootNode(tool), clampName)
    -- the cable leaves the clamp at the back of its sleeve (node "cableEnd")
    clamp = findNodeByName(clamp, "cableEnd") or clamp
    return function()
        if tool.isDeleted then
            return nil
        end
        local toolSpec = getToolSpec(tool)
        local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
        if connected ~= nil then
            local root = getRootNode(connected)
            if root == nil or not entityExists(root) then
                return nil
            end
            local p = spec.clipPoint
            if p ~= nil and p.vehicle == connected then
                return localToWorld(root, p.x + side * cfg.CLIP_SPREAD, p.y, p.z)
            end
            local x, y, z = getFallbackClipPoint(connected)
            return localToWorld(root, x + side * cfg.CLIP_SPREAD, y, z)
        end
        if clamp == nil or not entityExists(clamp) then
            return nil
        end
        local o = cfg.CLAMP_OFFSET
        return localToWorld(clamp, o[1], o[2], o[3])
    end
end

local function createCables(vehicle, tool)
    local spec = vehicle[SPEC]
    local cfg = config()
    spec.cables = { tool = tool, ropes = {} }
    for key, data in pairs({ pos = { "aRedRight", 1, cfg.COLOR_POS }, neg = { "aBlackRight", -1, cfg.COLOR_NEG } }) do
        local outlet = spec.outlets[key]
        if outlet ~= nil then
            local getEnd = makeEndGetter(vehicle, tool, data[1], data[2])
            spec.cables.ropes[key] = ADS_Cables.createCable({
                kind = ADS_Cables.KIND.ROPE,
                adaptive = true,
                startLeadLength = cfg.CABLE_START_LEAD_LENGTH,
                color = data[3],
                diameterScale = cfg.CABLE_DIAMETER_SCALE,
                getStart = function()
                    if vehicle.isDeleted or not entityExists(outlet) then
                        return nil
                    end
                    return getWorldTranslation(outlet)
                end,
                getEnd = getEnd,
                getStartDirection = function()
                    return localDirectionToWorld(outlet, 0, 0, 1)
                end,
                getFloorIgnoreObjects = function()
                    local toolSpec = getToolSpec(tool)
                    return vehicle, toolSpec ~= nil and toolSpec.connectedVehicleA or nil
                end
            })
        end
    end
end

local function onClipPointRaycast(probe, hitActorId, x, y, z, distance)
    if distance >= probe.distance then return true end
    local ownComponent = hitActorId == probe.root
    for _, component in ipairs(probe.vehicle.components or {}) do
        if component.node == hitActorId then ownComponent = true; break end
    end
    if ownComponent then
        probe.distance = distance
        local px, py, pz = worldToLocal(probe.root, x, y, z)
        probe.point.x, probe.point.y, probe.point.z = px, py - config().CLIP_CLEARANCE, pz
    end
    return true
end

--- Probe the centre of the chassis from below, once per connection. Cache in
--- vehicle space so the endpoint follows its movement without further scans.
local function updateClipPoint(spec, toolSpec)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
    if connected == nil then
        spec.clipPoint = nil
        return
    end
    if spec.clipPoint ~= nil and spec.clipPoint.vehicle == connected then
        return
    end
    local root = getRootNode(connected)
    if root == nil or not entityExists(root) then
        spec.clipPoint = nil
        return
    end
    local cfg, size = config(), connected.size or {}
    local bottom = tonumber(size.heightOffset) or 0
    local px, py, pz = getFallbackClipPoint(connected)
    local point = { vehicle = connected, x = px, y = py, z = pz }
    local x, y, z = localToWorld(root, point.x, bottom - cfg.CLIP_PROBE_BELOW, point.z)
    local dx, dy, dz = localDirectionToWorld(root, 0, 1, 0)
    local height = math.max(tonumber(size.height) or 3, 0) + 2 * cfg.CLIP_PROBE_BELOW
    local probe = { root = root, vehicle = connected, point = point,
        distance = math.huge, onClipPointRaycast = onClipPointRaycast }
    raycastAll(x, y, z, dx, dy, dz, height, "onClipPointRaycast", probe,
        CollisionFlag.VEHICLE, false, true)
    spec.clipPoint = point
end

local function updateCables(vehicle, tool)
    local spec = vehicle[SPEC]
    if not vehicle.isClient or ADS_Cables == nil then
        return
    end
    if tool == nil then
        ADS_MobileCharger.removeCables(vehicle)
        return
    end
    updateClipPoint(spec, getToolSpec(tool))
    if spec.cables ~= nil and (spec.cables.tool ~= tool or next(spec.cables.ropes) == nil) then
        ADS_MobileCharger.removeCables(vehicle)
    end
    if spec.cables == nil then
        createCables(vehicle, tool)
    end
end

-- ----------------------------------------------------------
--                         UPDATE
-- ----------------------------------------------------------

local function formatNumber(value)
    value = math.max(value or 0, 0)
    if value >= 999.5 then
        return "999"
    end
    return string.format("%d", math.floor(value + 0.5))
end

local function updateDisplay(vehicle, dt, connected)
    local spec = vehicle[SPEC]
    local cfg = config()
    spec.timer = (spec.timer + dt) % 60000
    local blinkOn = (spec.timer % cfg.BLINK_MS) < cfg.BLINK_MS / 2

    local readout = connected ~= nil and ADS_Electrical ~= nil and ADS_Electrical.getMobileChargerReadout ~= nil
        and ADS_Electrical.getMobileChargerReadout(connected) or nil

    if readout == nil then
        setLeds(spec, { ledPwr = true })
        setDisplay(spec, string.format("%.1f", ((ADS_Config.ELECTRICAL or {}).MOBILE_CHARGER_SOURCE_VOLTAGE_V or 12.6)))
        setUnit(spec, "V")
        setBar(spec, 0, nil)
        return
    end

    local soc = math.clamp(readout.soc or 0, 0, 1)
    local socLit = math.floor(soc * 5 + 0.0001)
    if readout.isCranking then
        setLeds(spec, { ledPwr = true, ledBoost = true })
        -- the starter current flickers a little
        spec.refreshTimer = spec.refreshTimer - dt
        if spec.refreshTimer <= 0 then
            spec.refreshTimer = cfg.REFRESH_MS / 2
            spec.crankShown = (readout.currentA or 0) * (0.94 + 0.06 * math.random())
        end
        setDisplay(spec, formatNumber(spec.crankShown))
        setUnit(spec, "A")
        setBar(spec, blinkOn and 5 or 0, nil)
        return
    end

    if readout.isFull then
        setLeds(spec, { ledPwr = true, ledFull = true })
        setDisplay(spec, "100")
        setUnit(spec, "PERCENT")
        setBar(spec, 5, nil)
        return
    end

    setLeds(spec, { ledPwr = true, ledChg = blinkOn })
    -- the running segment climbs from the charge level to the top
    local runStep = math.floor(spec.timer / cfg.BAR_STEP_MS) % (5 - socLit + 1)
    setBar(spec, socLit, socLit + runStep)
    spec.refreshTimer = spec.refreshTimer - dt
    if spec.refreshTimer <= 0 then
        spec.refreshTimer = cfg.REFRESH_MS
        spec.shownCurrent = readout.currentA or 0
        spec.shownSoc = soc * 100
    end
    if (spec.timer % (2 * cfg.ALTERNATE_MS)) < cfg.ALTERNATE_MS then
        setDisplay(spec, formatNumber(spec.shownCurrent))
        setUnit(spec, "A")
    else
        setDisplay(spec, formatNumber(math.min(spec.shownSoc or 0, 99)))
        setUnit(spec, "PERCENT")
    end
end

function ADS_MobileCharger:onUpdate(dt)
    local spec = self[SPEC]
    if not self.isClient then
        return
    end

    local tool, holder = getCablesOut(self)
    local toolSpec = getToolSpec(tool)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
    if connected ~= nil and connected.isDeleted then
        connected = nil
    end

    if spec.storedLeads ~= nil then
        show(spec, spec.storedLeads, tool == nil)
    end
    updateCables(self, tool)

    local inUse = tool ~= nil or (holder ~= nil and holder.isPlayerInRange)
    if not inUse then
        ADS_MobileCharger.sleep(self)
        return
    end
    spec.isAwake = true
    updateDisplay(self, dt, connected)
    self:raiseActive()
end

--- Hand tool holder hook: a player entered/left the trigger or the leads
--- were taken/stored; wake the charger so its display and leads follow.
function ADS_MobileCharger.onHolderChanged(holder)
    local vehicle = holder ~= nil and holder.parent or nil
    if vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil and vehicle.raiseActive ~= nil then
        if vehicle.isClient and holder:getHandTool() == holder:getSpawnedHandTool() then
            ADS_MobileCharger.removeCables(vehicle)
            vehicle[SPEC].clipPoint = nil
            show(vehicle[SPEC], vehicle[SPEC].storedLeads, true)
        end
        vehicle:raiseActive()
    end
end
