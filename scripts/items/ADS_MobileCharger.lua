-- ==========================================================
--  ADS_MobileCharger: display, lamps and leads of the mobile charger
--  (objects/mobileCharger/mobileCharger.xml).
--
--  * Housing: only the powder-coated shell and its metal covers use the shop color.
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
--    Connected clamps use their native holder to free the player's hands,
--    but remain visually on the vehicle. On a loose battery part the leads
--    end in the clamps shown on its posts (ADS_ConsumablePack.setChargerSource,
--    applied here on every peer from the jumper state). Empty hands can disconnect them
--    by clicking the vehicle. While connected, lifting/pushing the charger
--    and taking its parked clamps are blocked.
--  * Display and ropes: every client derives them from the holder and jumper
--    cable states the game and ADS already synchronise, and from the battery
--    values ADS streams. Nothing is saved or sent.
-- ==========================================================

ADS_MobileCharger = {}

local SPEC = "spec_" .. g_currentModName .. ".adsMobileCharger"
local HAND_TOOL_SPEC = "spec_" .. g_currentModName .. ".adsHandTools"
local connectedTools, toolTargets = {}, {}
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

function ADS_MobileCharger.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", ADS_MobileCharger.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterable", ADS_MobileCharger.getIsEnterable)
end

function ADS_MobileCharger.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_MobileCharger)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_MobileCharger)
end

function ADS_MobileCharger:onLoad(savegame)
    local spec = self[SPEC]
    local body = findInVehicle(self, "body")
    if body ~= nil then
        -- The i3d body has no named slots. Bind just materials 200 and 204 before the game applies the color configuration.
        setMaterialSlotName(body, 0, "adsMobileChargerHousing")
        setMaterialSlotName(body, 4, "adsMobileChargerCovers")
    end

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

--- Connection lookup is derived from the existing jumper state event on
--- every peer; no new persistent field or network payload is needed.
function ADS_MobileCharger.onCableStateChanged(tool, isRemoved)
    local tether = tool.spec_tethered
    local holder = tether ~= nil and tether.attachedHolder or nil
    local source = holder ~= nil and holder.parent or nil
    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(source) and source.isClient then
        source:raiseActive()
    end
    local previous = toolTargets[tool]
    if previous ~= nil and connectedTools[previous] == tool then connectedTools[previous] = nil end
    local spec = getToolSpec(tool)
    local target = not isRemoved and not tool.isDeleted and spec ~= nil and spec.isMobileChargerCables and spec.connectedVehicleA or nil
    toolTargets[tool] = target
    if target ~= nil then connectedTools[target] = tool end
    -- clamps on a loose battery's posts follow the connection on every peer
    if ADS_ConsumablePack ~= nil then
        if previous ~= nil and previous ~= target and not previous.isDeleted and ADS_ConsumablePack.isPack(previous) then
            ADS_ConsumablePack.setChargerSource(previous, nil)
        end
        if target ~= nil and ADS_ConsumablePack.isPack(target) then
            local tethered = tool.spec_tethered
            local holder = tethered ~= nil and tethered.attachedHolder or nil
            ADS_ConsumablePack.setChargerSource(target, holder ~= nil and holder.parent or tool)
        end
    end
end

function ADS_MobileCharger.getIsConnected(vehicle)
    if vehicle == nil then return false end
    local holder
    if vehicle[SPEC] ~= nil then
        holder = getHolder(vehicle)
    elseif ADS_FieldServiceSkid ~= nil then
        holder = ADS_FieldServiceSkid.getChargerMount(vehicle)
    end
    local spec = getToolSpec(holder ~= nil and holder:getSpawnedHandTool() or nil)
    return spec ~= nil and spec.connectedVehicleA ~= nil
end

function ADS_MobileCharger.getCanBePickedUp(self, superFunc, player)
    if ADS_MobileCharger.getIsConnected(self) then return false end
    return superFunc(self, player)
end

function ADS_MobileCharger.getIsEnterable(self, superFunc, ...)
    if ADS_MobileCharger.getIsConnected(self) then return false end
    return superFunc(self, ...)
end

--- Called behind the existing player targeter's scan, including clients
--- whose electrical solver does not hold the server's source reference.
function ADS_MobileCharger.getDisconnectTarget(player)
    if player == nil or not player.isControlled or player:getIsInVehicle()
        or player:getAreHandsHoldingObject() or player:getIsHoldingHandTool() or player.targeter == nil then
        return nil
    end
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    local target = node ~= nil and g_currentMission:getNodeObject(node) or nil
    if target ~= nil and target.getRootVehicle ~= nil then target = target:getRootVehicle() end
    local tool = target ~= nil and connectedTools[target] or nil
    if tool ~= nil and adsHandTools.canDisconnectMobileCharger(tool, target, player) then
        return tool, target
    end
    return nil
end

--- The spawned jumper cables while carried or connected, else nil.
local function getCablesOut(holder)
    if holder == nil or not holder:getSpawnsHandTool() then
        return nil, holder
    end
    local tool = holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted then return nil, holder end
    local toolSpec = getToolSpec(tool)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA ~= nil
    if holder:getHandTool() ~= nil and not connected then return nil, holder end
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

function ADS_MobileCharger.removeCables(vehicle, spec)
    spec = spec or vehicle[SPEC]
    if spec == nil or spec.cables == nil then
        return
    end
    for _, cable in pairs(spec.cables.ropes) do
        ADS_Cables.deleteCable(cable)
    end
    spec.cables = nil
end

--- Clamp end of one lead: the clamp in the hand, or the clip point on the
--- connected vehicle.
local function getBatteryCableEnd(tool, side)
    local toolSpec = getToolSpec(tool)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
    if connected == nil or connected.isDeleted or ADS_ConsumablePack == nil or not ADS_ConsumablePack.isPack(connected) then
        return nil
    end
    local node = ADS_ConsumablePack.getChargerCableEnd(connected, side > 0)
    return node ~= nil and entityExists(node) and node or nil
end

local function makeEndGetter(spec, tool, clampName, side)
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
        local batteryEnd = getBatteryCableEnd(tool, side)
        if batteryEnd ~= nil then
            return getWorldTranslation(batteryEnd)
        end
        if connected ~= nil then
            local root = getRootNode(connected)
            if root == nil or not entityExists(root) then
                return nil
            end
            spec.clipPoint = ADS_Cables.getVehicleClipPoint(connected, spec.clipPoint, cfg)
            local p = spec.clipPoint
            if p == nil then return nil end
            return localToWorld(root, p.x + side * cfg.CLIP_SPREAD, p.y, p.z)
        end
        if clamp == nil or not entityExists(clamp) then
            return nil
        end
        local o = cfg.CLAMP_OFFSET
        return localToWorld(clamp, o[1], o[2], o[3])
    end, function()
        -- out of the clamp sleeve while the clamp is free; nil (curve from
        -- below) while it sits on the connected vehicle
        local toolSpec = getToolSpec(tool)
        local d = cfg.CLAMP_EXIT_DIRECTION
        local batteryEnd = not tool.isDeleted and getBatteryCableEnd(tool, side) or nil
        if batteryEnd ~= nil then
            return localDirectionToWorld(batteryEnd, d[1], d[2], d[3])
        end
        if tool.isDeleted or (toolSpec ~= nil and toolSpec.connectedVehicleA ~= nil)
            or clamp == nil or not entityExists(clamp) then
            return nil
        end
        return localDirectionToWorld(clamp, d[1], d[2], d[3])
    end
end

local function createCables(vehicle, spec, tool)
    local cfg = config()
    spec.cables = { tool = tool, ropes = {} }
    for key, data in pairs({ pos = { "aRedRight", 1, cfg.COLOR_POS }, neg = { "aBlackRight", -1, cfg.COLOR_NEG } }) do
        local outlet = spec.outlets[key]
        if outlet ~= nil then
            local getEnd, getEndDirection = makeEndGetter(spec, tool, data[1], data[2])
            spec.cables.ropes[key] = ADS_Cables.createCable({
                kind = ADS_Cables.KIND.ROPE,
                adaptive = true,
                startLeadLength = cfg.CABLE_START_LEAD_LENGTH,
                endLeadLength = cfg.CABLE_END_LEAD_LENGTH,
                getEndDirection = getEndDirection,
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

local function updateCables(vehicle, spec, tool)
    if not vehicle.isClient or ADS_Cables == nil then
        return
    end
    if tool == nil then
        ADS_MobileCharger.removeCables(vehicle, spec)
        return
    end
    local toolSpec = getToolSpec(tool)
    spec.clipPoint = ADS_Cables.getVehicleClipPoint(
        toolSpec ~= nil and toolSpec.connectedVehicleA or nil, spec.clipPoint, config())
    if spec.cables ~= nil and (spec.cables.tool ~= tool or next(spec.cables.ropes) == nil) then
        ADS_MobileCharger.removeCables(vehicle, spec)
    end
    if spec.cables == nil then
        createCables(vehicle, spec, tool)
    end
end

function ADS_MobileCharger.updateStationCables(station)
    local holder, spec = ADS_FieldServiceSkid.getChargerMount(station)
    if holder == nil then return end
    local tool = getCablesOut(holder)
    updateCables(station, spec, tool)
    if tool == nil then spec.clipPoint = nil end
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

    local holder = getHolder(self)
    local tool = getCablesOut(holder)
    local toolSpec = getToolSpec(tool)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
    if connected ~= nil and connected.isDeleted then
        connected = nil
    end

    if spec.storedLeads ~= nil then
        show(spec, spec.storedLeads, tool == nil)
    end
    updateCables(self, spec, tool)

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
    if vehicle ~= nil and ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(vehicle) then
        if vehicle.isClient then vehicle:raiseActive() end
        return
    end
    if vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil and vehicle.raiseActive ~= nil then
        local tool = holder:getSpawnedHandTool()
        local toolSpec = getToolSpec(tool)
        local connected = toolSpec ~= nil and toolSpec.connectedVehicleA ~= nil
        if vehicle.isClient and holder:getHandTool() == tool and not connected then
            ADS_MobileCharger.removeCables(vehicle)
            vehicle[SPEC].clipPoint = nil
            show(vehicle[SPEC], vehicle[SPEC].storedLeads, true)
        end
        vehicle:raiseActive()
    end
end
