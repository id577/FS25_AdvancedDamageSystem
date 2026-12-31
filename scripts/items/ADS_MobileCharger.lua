-- ==========================================================
--  ADS_MobileCharger: power, display and leads of the MC 60 and BS 140.
--  The portable BS 140 has a 0-30 A meter and no stored energy. The target
--  selects 12/24 V automatically, with no switch or replicated mode.
--  Its chargerLeads mesh includes the parked clamps. ADS_HandTools hides
--  the spawned hand tool's clamp meshes while it is in the holder.
--  The station lead renderer
--  also swaps the SU-400 parked clamps while the cables are out or connected.
--
--  * Housing: only the powder-coated shell and its metal covers use the shop color.
--  * Display: three 7-segment digits (one shape per digit and value),
--    a decimal point, unit lamps A / % / V and a five-segment SOC bar.
--    LEDs: PWR, CHG, FULL, BOOST.
--      idle (player at the charger or leads out): PWR and the charge of the
--                built-in battery (%, bar). On mains CHG blinks until it is FULL
--      charging: CHG blinks, the display alternates charge current (A) and
--                battery charge (%), the SOC bar fills with a running
--                segment
--      full: FULL, 100 %, the bar is full
--      starter cranking: BOOST, the starter current
--      built-in battery low: PWR blinks; empty: 0 % and no output
--    Asleep (all dark, no updates) when nobody uses it.
--  * Leads: while the clamps are out of the pocket, two cables run from the
--    front of the MC-60 over the cover when taken from the sides or back.
--    Adaptive curves link the cable glands (cableOutletPos / cableOutletNeg)
--    to the clamps in the player's hand. The short stored leads in the pocket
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
--  * MC 60 built-in battery (ELECTRICAL.MOBILE_CHARGER_BATTERY_AH) supplies
--    the output away from mains. ADS_Electrical asks getAvailableAh and
--    reports the use to consumeServer. The service skid and the Daily run
--    their chargers off their own supply. With "Equipment needs power" off
--    (ELECTRICAL.EQUIPMENT_NEEDS_POWER) the charger shows and gives a full
--    battery, but the stored charge stays as it was for switching back on.
--  * Mains (ADS_MainsCord): a plugged-in charger takes its output directly from
--    the outlet and recharges the built-in battery (rechargeServer).
--    getMainsLoadKW keeps output demand separate when the internal battery
--    fills during a generator fuel interval.
--    ADS_Electricity meters the Ah delivered through both paths with conversion losses.
--    flushOutput settles the connected battery before the supply or its owner changes.
--    Saving and power-setting changes also settle the final interval from a
--    generator or Daily through the mains cord.
--  * Display and ropes: clients resolve a parked connection from the tool's
--    initial stream on join and follow jumper events thereafter. The server
--    sends output current from the electrical solve, including vehicle loads.
--    Only the MC 60 saves and replicates stored charge. Empty and full are
--    exact boundaries even though intermediate readings use half-Ah steps.
-- ==========================================================

ADS_MobileCharger = {}

local SPEC = "spec_" .. g_currentModName .. ".adsMobileCharger"
local PORTABLE_TYPE = g_currentModName .. ".adsPortableCharger"
local HAND_TOOL_SPEC = "spec_" .. g_currentModName .. ".adsHandTools"
local SAVE_KEY = "." .. g_currentModName .. ".adsMobileCharger"
local CHARGE_STEP_AH = 0.5 -- streamed resolution of the built-in battery
local CHARGE_BITS = 9
local CURRENT_BITS = 12 -- tenths of an amp, including the MC 60's 350 A boost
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

-- ==========================================================
--                      BUILT-IN BATTERY
-- ==========================================================

local function isBatteryUsed()
    return ADS_MainsCord == nil or ADS_MainsCord.isPowerRequired()
end

function ADS_MobileCharger.isPortable(source)
    return source ~= nil and source.typeName == PORTABLE_TYPE
end

--- Usable charge (Ah). It is stored in ampere-hours, so changing the capacity
--- setting can only leave some of it unused and never adds any.
local function getChargeAh(spec)
    return math.min(spec.chargeAh, ADS_Config.ELECTRICAL.MOBILE_CHARGER_BATTERY_AH)
end

local function syncChargeStep(vehicle, spec)
    local chargeAh = spec.chargeAh
    -- Reserve zero for empty and the capacity step for a truly full battery.
    local capacity = ADS_Config.ELECTRICAL.MOBILE_CHARGER_BATTERY_AH
    local step = math.min(math.ceil(chargeAh / CHARGE_STEP_AH), 2 ^ CHARGE_BITS - 1)
    if chargeAh < capacity then
        step = math.min(step, math.ceil(capacity / CHARGE_STEP_AH) - 1)
    end
    if step ~= spec.sentCharge then
        spec.sentCharge = step
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function setChargeAh(vehicle, chargeAh)
    local spec = vehicle[SPEC]
    spec.chargeAh = chargeAh < 1e-4 and 0 or chargeAh
    if vehicle.isServer then syncChargeStep(vehicle, spec) end
end

function ADS_MobileCharger.onConfigChanged()
    if not ADS_MainsCord or not ADS_MainsCord.appliances then return end
    -- Re-evaluate the full boundary even on sleeping chargers. Keep stored Ah.
    for vehicle in pairs(ADS_MainsCord.appliances) do
        local spec = vehicle[SPEC]
        if vehicle.isServer and spec and spec.chargeAh ~= nil then
            syncChargeStep(vehicle, spec)
        end
    end
end

function ADS_MobileCharger.setOutputCurrentServer(source, amps)
    local spec = source and source[SPEC]
    if not spec or not source.isServer or source.isDeleted or source.isDeleting then return end
    local step = math.clamp(math.floor(amps * 10 + 0.5), 0, 2 ^ CURRENT_BITS - 1)
    if step ~= spec.currentStep then
        spec.currentStep = step
        source:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function ADS_MobileCharger.getMeterCurrentA(source)
    local spec = source and source[SPEC]
    return spec and spec.currentStep and spec.currentStep / 10 or nil
end

--- Shown charge (0-1): always full while equipment needs no power.
local function getChargeLevel(spec)
    if not isBatteryUsed() then return 1 end
    return getChargeAh(spec) / ADS_Config.ELECTRICAL.MOBILE_CHARGER_BATTERY_AH
end

function ADS_MobileCharger.prerequisitesPresent(specializations)
    return true
end

function ADS_MobileCharger.initSpecialization()
    local key = "vehicles.vehicle(?)" .. SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, key .. "#chargeAh", "Charge of the built-in battery (Ah)")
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
    for _, event in ipairs({"onPostLoad", "saveToXMLFile", "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, ADS_MobileCharger)
    end
end

function ADS_MobileCharger:onLoad(savegame)
    local spec = self[SPEC]
    spec.storedLeads = findInVehicle(self, "chargerLeads")
    spec.outlets = { pos = findInVehicle(self, "cableOutletPos"), neg = findInVehicle(self, "cableOutletNeg") }
    spec.shown = {}
    spec.refreshTimer = 0
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.currentStep = 0
    if ADS_MobileCharger.isPortable(self) then
        spec.needle = findInVehicle(self, "ammeterNeedle")
        spec.isAwake = false
        return
    end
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
    setChargeAh(self, ADS_Config.ELECTRICAL.MOBILE_CHARGER_BATTERY_AH)

    -- Everything that can light up starts dark.
    spec.isAwake = true
    spec.timer = 0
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

local function setAmmeter(spec, amps)
    -- The exported needle rests at zero. The printed scale spans 106 degrees.
    amps = math.clamp(amps, 0, 30)
    if spec.needle ~= nil and spec.shownCurrent ~= amps then
        setRotation(spec.needle, 0, 0, -math.rad(106) * amps / 30)
        spec.shownCurrent = amps
    end
end

function ADS_MobileCharger.sleep(vehicle)
    local spec = vehicle[SPEC]
    if not spec.isAwake then
        return
    end
    if ADS_MobileCharger.isPortable(vehicle) then
        setAmmeter(spec, 0)
        spec.refreshTimer = 0
        spec.isAwake = false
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

--- The initial stream and live events share the same disconnect lookup.
function ADS_MobileCharger.onCableStateChanged(tool, isRemoved)
    local tether = tool.spec_tethered
    local holder = tether ~= nil and tether.attachedHolder or nil
    local source = holder ~= nil and holder.parent or nil
    -- On join the source may have gone to sleep before its target streamed in.
    if source ~= nil and source.isClient and not source.isDeleted and not source.isDeleting
        and (source[SPEC] ~= nil or (ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(source)))
        and not ADS_Utils.isHeadlessServer() then
        source:raiseActive()
    end
    local previous = toolTargets[tool]
    if previous ~= nil and connectedTools[previous] == tool then connectedTools[previous] = nil end
    local spec = getToolSpec(tool)
    local target = not isRemoved and not tool.isDeleted and spec ~= nil and spec.isMobileChargerCables and spec.connectedVehicleA or nil
    if spec ~= nil and tool.isServer and previous ~= target then spec.looseBatteryChargeMs = 0 end
    toolTargets[tool] = target
    if target ~= nil then connectedTools[target] = tool end
    -- clamps on a loose battery's posts follow the connection on every peer
    if ADS_ConsumablePack ~= nil then
        if previous ~= nil and previous ~= target and not previous.isDeleted and ADS_ConsumablePack.isPack(previous) then
            ADS_ConsumablePack.setChargerSource(previous, nil)
        end
        if target ~= nil and ADS_ConsumablePack.isPack(target) then
            ADS_ConsumablePack.setChargerSource(target, source or tool)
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

--- The deployed tool and whether its parked model should be shown.
local function getCablesOut(holder)
    if holder == nil or not holder:getSpawnsHandTool() then
        return nil, false
    end
    local tool = holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted then return nil, false end
    local toolSpec = getToolSpec(tool)
    if toolSpec ~= nil then
        if toolSpec.connectedVehicleA ~= nil then return tool, false end
        -- During join the target can be streamed later than the holder.
        if toolSpec.pendingJumperVehicleAId ~= nil then return nil, false end
    end
    local storedTool = holder:getHandTool()
    if storedTool ~= nil then return nil, storedTool == tool end
    return tool, false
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
    local guide = vehicle[SPEC] == spec and not ADS_MobileCharger.isPortable(vehicle) and cfg.CASE_GUIDE or nil
    spec.cables = { tool = tool, ropes = {} }
    for key, data in pairs({ pos = { "aRedRight", 1, cfg.COLOR_POS }, neg = { "aBlackRight", -1, cfg.COLOR_NEG } }) do
        local outlet = spec.outlets[key]
        if outlet ~= nil then
            local getEnd, getEndDirection = makeEndGetter(spec, tool, data[1], data[2])
            spec.cables.ropes[key] = ADS_Cables.createCable({
                kind = ADS_Cables.KIND.ROPE,
                adaptive = true,
                guide = guide, guideRoot = guide and getRootNode(vehicle),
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
    local tool, parked = getCablesOut(holder)
    -- Connected clamps can be back in the native holder while both leads
    -- still run to the vehicle. Only show the parked pair once disconnected.
    show(spec, spec.storedLeads, parked)
    updateCables(station, spec, tool)
    if tool == nil then spec.clipPoint = nil end
end

-- ----------------------------------------------------------
--                    SUPPLY AND RECHARGING
-- ----------------------------------------------------------

local function getMainsKWPerAmp(vehicle, target)
    local C = ADS_Config.ELECTRICAL
    local voltage = C.MOBILE_CHARGER_SOURCE_VOLTAGE_V
    -- The electrical solver uses a 12 V reference. Bill the BS 140 at the
    -- connected battery's voltage, including an individual battery on the floor.
    if ADS_MobileCharger.isPortable(vehicle) and target ~= nil then
        voltage = voltage * ADS_Electrical.getChargerVoltageMultiplier(target)
    end
    return voltage / (1000 * C.MOBILE_CHARGER_MAINS_EFFICIENCY)
end

local function meterMainsCharge(vehicle, amountAh, startMs, endMs, target)
    if ADS_Electricity ~= nil and amountAh > 0 then
        ADS_Electricity.addEnergy(vehicle, amountAh * getMainsKWPerAmp(vehicle, target), startMs, endMs)
    end
end

--- Server: settle the current target while the old supply is still available.
function ADS_MobileCharger.flushOutput(vehicle, expectedTarget)
    if not vehicle.isServer or vehicle[SPEC] == nil or ADS_Electrical == nil then return end
    local holder = getHolder(vehicle)
    local toolSpec = getToolSpec(holder ~= nil and holder:getSpawnedHandTool() or nil)
    local target = toolSpec ~= nil and toolSpec.isMobileChargerCables and toolSpec.connectedVehicleA or nil
    if expectedTarget ~= nil and target ~= expectedTarget then return end
    if target == nil or not target.isServer or target.isDeleted or target.isDeleting then return end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(target) then
        local elapsedMs = toolSpec.looseBatteryChargeMs or 0
        if ADS_ConsumablePack.getChargerSource(target) == vehicle then
            toolSpec.looseBatteryChargeMs = 0
            ADS_Electrical.chargeLooseBatteryServer(target, elapsedMs / 1000)
        end
        return
    end

    local spec = target.spec_AdvancedDamageSystem
    if spec ~= nil and ADS_Electrical.isMobileChargerConnection(spec.externalPowerConnection, vehicle)
        and ADS_Electrical.isValidMobileChargerTarget(target) then
        ADS_Electrical.flushElectricalInterval(target)
    end
end

--- Called by the live cord. The two DC loads are independent: with full
--- batteries the charger can still support a vehicle's electrical loads.
function ADS_MobileCharger.getMainsLoadKW(vehicle, hours, previous, chargeSince, fullAtMs)
    local spec = vehicle[SPEC]
    if spec == nil or not isBatteryUsed() or ADS_MainsCord.getPoweredOutlet(vehicle) == nil then return 0 end
    local C = ADS_Config.ELECTRICAL
    local remaining = ADS_MobileCharger.isPortable(vehicle) and 0 or C.MOBILE_CHARGER_BATTERY_AH - getChargeAh(spec)
    local current = C.MOBILE_CHARGER_MAINS_CURRENT_A
    local amps = remaining > 0 and current or 0
    local holder = getHolder(vehicle)
    local toolSpec = getToolSpec(holder ~= nil and holder:getSpawnedHandTool() or nil)
    local target = toolSpec and toolSpec.connectedVehicleA
    if target ~= nil then
        amps = amps + ADS_Electrical.getMobileChargerOutputA(target, vehicle)
    end
    if amps == 0 and ADS_MobileCharger.isPortable(vehicle) then return 0 end
    local kwPerAmp = getMainsKWPerAmp(vehicle, target)
    return ADS_MainsCord.getBatteryLoadKW(amps, kwPerAmp, current, remaining, hours, previous, chargeSince, fullAtMs)
end

--- Charge the source can still deliver (Ah). Unlimited on mains, while equipment
--- needs no power, and for the chargers of the service vehicles.
function ADS_MobileCharger.getAvailableAh(source)
    local spec = source ~= nil and source[SPEC] or nil
    if spec == nil or not isBatteryUsed() then return math.huge end
    local outlet = ADS_MainsCord.getPoweredOutlet(source)
    if outlet ~= nil then
        local state = outlet.adsPowerOutlet
        return math.huge, state ~= nil and state.mobile == nil and state.generator == nil
    end
    if ADS_MobileCharger.isPortable(source) then return 0 end
    return getChargeAh(spec)
end

--- Server: charge (Ah) the charger has delivered.
function ADS_MobileCharger.consumeServer(source, amountAh, startMs, endMs, target)
    local spec = source ~= nil and source[SPEC] or nil
    if spec == nil or not source.isServer or not isBatteryUsed() or amountAh <= 0 then return end
    if ADS_MainsCord.getPoweredOutlet(source) ~= nil then
        meterMainsCharge(source, amountAh, startMs, endMs, target)
        return
    end
    if ADS_MobileCharger.isPortable(source) then return end
    setChargeAh(source, math.max(getChargeAh(spec) - amountAh, 0))
end

--- Server: the cord has confirmed power for this mission-time interval.
function ADS_MobileCharger.rechargeServer(vehicle, hours, startMs, endMs)
    local spec = vehicle[SPEC]
    if spec == nil or not vehicle.isServer or not isBatteryUsed() or hours <= 0 or ADS_MobileCharger.isPortable(vehicle) then return end
    local C = ADS_Config.ELECTRICAL
    local chargeAh = getChargeAh(spec)
    if chargeAh < C.MOBILE_CHARGER_BATTERY_AH then
        setChargeAh(vehicle, math.min(chargeAh + C.MOBILE_CHARGER_MAINS_CURRENT_A * hours, C.MOBILE_CHARGER_BATTERY_AH))
        local acceptedAh = spec.chargeAh - chargeAh
        -- The input is constant only until the built-in battery fills up.
        if acceptedAh > 0 and startMs ~= nil and endMs ~= nil then
            endMs = math.min(endMs, startMs + acceptedAh / C.MOBILE_CHARGER_MAINS_CURRENT_A * 3600000)
        end
        meterMainsCharge(vehicle, acceptedAh, startMs, endMs)
        if spec.chargeAh == C.MOBILE_CHARGER_BATTERY_AH then return endMs end
    end
end

-- ----------------------------------------------------------
--                    SAVEGAME AND NETWORK
-- ----------------------------------------------------------

--- Saves from before the built-in battery load a full charger.
function ADS_MobileCharger:onPostLoad(savegame)
    if savegame == nil or ADS_MobileCharger.isPortable(self) then return end
    local chargeAh = savegame.xmlFile:getValue(savegame.key .. SAVE_KEY .. "#chargeAh")
    if chargeAh ~= nil then setChargeAh(self, math.max(chargeAh, 0)) end
end

function ADS_MobileCharger:saveToXMLFile(xmlFile, key)
    if ADS_MobileCharger.isPortable(self) then return end
    xmlFile:setValue(key .. "#chargeAh", self[SPEC].chargeAh)
end

local function writeMeter(vehicle, streamId)
    local spec = vehicle[SPEC]
    if not ADS_MobileCharger.isPortable(vehicle) then
        streamWriteUIntN(streamId, spec.sentCharge, CHARGE_BITS)
    end
    if streamWriteBool(streamId, spec.currentStep ~= 0) then
        streamWriteUIntN(streamId, spec.currentStep, CURRENT_BITS)
    end
end

local function readMeter(vehicle, streamId)
    local spec = vehicle[SPEC]
    if not ADS_MobileCharger.isPortable(vehicle) then
        spec.sentCharge = streamReadUIntN(streamId, CHARGE_BITS)
        spec.chargeAh = spec.sentCharge * CHARGE_STEP_AH
    end
    spec.currentStep = streamReadBool(streamId) and streamReadUIntN(streamId, CURRENT_BITS) or 0
end

function ADS_MobileCharger:onWriteStream(streamId, connection)
    if not connection:getIsServer() then writeMeter(self, streamId) end
end

function ADS_MobileCharger:onReadStream(streamId, connection)
    if connection:getIsServer() then readMeter(self, streamId) end
end

function ADS_MobileCharger:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        writeMeter(self, streamId)
    end
end

function ADS_MobileCharger:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then readMeter(self, streamId) end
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

-- The built-in battery as a percentage: 100 only when full, 0 only when empty.
local function formatCharge(charge)
    if charge <= 0 then return "0" end
    return formatNumber(math.clamp(math.floor(charge * 100 + 0.5), 1, charge >= 1 and 100 or 99))
end

local function updateDisplay(vehicle, dt, connected)
    local spec = vehicle[SPEC]
    local cfg = config()
    if ADS_MobileCharger.isPortable(vehicle) then
        if connected == nil then
            spec.refreshTimer = 0
            setAmmeter(spec, 0)
            return
        end
        spec.refreshTimer = spec.refreshTimer - dt
        if spec.refreshTimer > 0 then return end
        spec.refreshTimer = cfg.REFRESH_MS
        local readout = ADS_MobileCharger.getAvailableAh(vehicle) > 0
            and ADS_Electrical.getMobileChargerReadout(connected, vehicle)
        setAmmeter(spec, readout and readout.currentA or 0)
        return
    end
    spec.timer = (spec.timer + dt) % 60000
    local blinkOn = (spec.timer % cfg.BLINK_MS) < cfg.BLINK_MS / 2

    local charge, isOnMains = getChargeLevel(spec), ADS_MainsCord.getPoweredOutlet(vehicle) ~= nil
    local isEmpty = ADS_MobileCharger.getAvailableAh(vehicle) <= 0
    local power = isOnMains or charge > cfg.LOW_CHARGE or blinkOn
    if isEmpty then connected = nil end

    local readout = connected ~= nil and ADS_Electrical ~= nil and ADS_Electrical.getMobileChargerReadout ~= nil
        and ADS_Electrical.getMobileChargerReadout(connected, vehicle) or nil

    if readout == nil then
        local isFull = charge >= 1
        local lit = isEmpty and 0 or math.max(math.floor(charge * 5), isOnMains and 0 or 1)
        local runner
        if isOnMains and not isFull then
            runner = lit + math.floor(spec.timer / cfg.BAR_STEP_MS) % (5 - lit + 1)
        end
        setLeds(spec, { ledPwr = power, ledChg = isOnMains and not isFull and blinkOn, ledFull = isOnMains and isFull })
        setDisplay(spec, formatCharge(charge))
        setUnit(spec, "PERCENT")
        setBar(spec, lit, runner)
        return
    end

    local soc = math.clamp(readout.soc or 0, 0, 1)
    local socLit = math.floor(soc * 5 + 0.0001)
    if readout.isCranking then
        setLeds(spec, { ledPwr = power, ledBoost = true })
        -- The server's starter load already varies during a crank.
        setDisplay(spec, formatNumber(readout.currentA))
        setUnit(spec, "A")
        setBar(spec, blinkOn and 5 or 0, nil)
        return
    end

    if readout.isFull then
        setLeds(spec, { ledPwr = power, ledFull = true })
        setDisplay(spec, "100")
        setUnit(spec, "PERCENT")
        setBar(spec, 5, nil)
        return
    end

    setLeds(spec, { ledPwr = power, ledChg = blinkOn })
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
    if not self.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    local holder = getHolder(self)
    local tool, parked = getCablesOut(holder)
    local toolSpec = getToolSpec(tool)
    local connected = toolSpec ~= nil and toolSpec.connectedVehicleA or nil
    if connected ~= nil and connected.isDeleted then
        connected = nil
    end

    show(spec, spec.storedLeads, parked)
    updateCables(self, spec, tool)

    local inUse = tool ~= nil or ADS_MainsCord.getHolder(self) ~= nil or (holder ~= nil and holder.isPlayerInRange)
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
        if vehicle.isClient and not ADS_Utils.isHeadlessServer() then
            if ADS_FieldServiceSkid.getChargerMount(vehicle) == holder then
                ADS_MobileCharger.updateStationCables(vehicle)
            end
            vehicle:raiseActive()
        end
        return
    end
    if vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil and vehicle.raiseActive ~= nil then
        if vehicle.isClient and not ADS_Utils.isHeadlessServer() then
            local spec = vehicle[SPEC]
            local _, parked = getCablesOut(holder)
            if parked then
                ADS_MobileCharger.removeCables(vehicle)
                spec.clipPoint = nil
            end
            if parked or ADS_MobileCharger.isPortable(vehicle) then
                show(spec, spec.storedLeads, parked)
            end
        end
        vehicle:raiseActive()
    end
end
