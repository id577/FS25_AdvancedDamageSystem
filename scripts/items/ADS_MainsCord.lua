-- ==========================================================
--  ADS_MainsCord: the coiled mains cord of a workshop appliance (the mobile
--  charger, air compressor, oil dispenser, oil drain cart and portable room
--  heaters), a vehicle specialization.
--
--  The player takes the plug from its cup on the appliance and puts it into
--  an ADS power outlet (wall, post, Daily or generator). The outlet is busy meanwhile
--  (ADS_PowerOutlet.setAppliance). Connected equipment and mobile supplies can
--  move within cable reach. A supply can lose power while the plug stays in.
--  The appliance stays in place while the plug is held. The server validates
--  requests and stows the cord when either end goes out of reach or is removed.
--  The HUD can preview plug and unplug points on the far side of a mobile socket.
--  Low side outlets on the MC-60 and AC-100 route the cord around the wheels.
--  Appliances ask getIsPowered or getPoweredOutlet; the MC-60 and optional
--  FD-200 and OD-65 packs share the charging clock and the generator's load cutoff.
--  A depleted generator can cover only part of the final recharge interval.
--  A stretched charger cord keeps its last interval's demand until stowed.
--  A generator reading advances its pump charging clocks. Before a pump
--  restarts charging, close the fuel interval that contains the last cutoff.
--  getLoadKW reads actual use on demand, including the pumps' server
--  requests, receiver refills, the charger's own battery and the heater thermostat. A cord
--  alone consumes nothing.
--  Grid metering follows both cord ends. Settle the old supply before a
--  transfer, including partial battery recharge and thermostat intervals.
--
--  With "Equipment needs power" off (ELECTRICAL.EQUIPMENT_NEEDS_POWER) every
--  appliance counts as powered, the cord stays coiled, and one that is out is
--  stowed as soon as the server applies the setting. Nothing recharges in that mode.
--
--  I3D nodes, found by name: mainsCordStored (coil and plug, hidden while the
--  plug is out), mainsPlugPoint (in-world point at the cup), mainsCableOutlet
--  (the cord leaves the appliance along +z). An appliance without them is
--  always powered.
--
--  The connected outlet is saved and sent with its socket number on banks
--  and generators. A plug in the hand lives in the session. Every client draws
--  the plug and cord from that state.
--  A joining client retries a busy endpoint until the old cord is released.
-- ==========================================================

ADS_MainsCord = {}
local M = ADS_MainsCord

local SPEC = "spec_" .. g_currentModName .. ".adsMainsCord"
local CHARGER_SPEC = "spec_" .. g_currentModName .. ".adsMobileCharger"
local SAVE_KEY = "." .. g_currentModName .. ".adsMainsCord"
local MOD_DIRECTORY = g_currentModDirectory
local PLUG_FILE = "objects/powerOutlets/powerPlug.i3d"
local CORD_COLOR = { 0.03, 0.03, 0.03 }
local CORD_LEAD_M = 0.03
local CHARGER_CART = g_currentModName .. ".adsPushableMobileCharger"
local COMPRESSOR_CART = g_currentModName .. ".adsPushableAirCompressor"

-- Loaded appliances; the ones with the plug out of its cup; the plug's carrier;
-- saved outlet IDs that wait for the mission start.
M.appliances = {}
local activeCords, heldCords, savedOutlets = {}, {}, {}
local elapsedMs = 0

local function config()
    return ADS_Config.HAND_TOOLS.MAINS_CORD
end

local function hasNode(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

local function findNodeByName(node, name)
    if getName(node) == name then return node end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findNodeByName(getChildAt(node, i), name)
        if found ~= nil then return found end
    end
end

local function findInVehicle(vehicle, name)
    for _, component in ipairs(vehicle.components or {}) do
        local node = findNodeByName(component.node, name)
        if node ~= nil then return node end
    end
end

-- ----------------------------------------------------------
--                    SPECIALIZATION
-- ----------------------------------------------------------

function M.prerequisitesPresent(specializations)
    return true
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)" .. SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, key .. "#outletUniqueId", "Power outlet the mains cord is plugged into")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT, key .. "#outletSocket", "Socket number on a generator or outlet bank")
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterable", M.getIsEnterable)
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onDelete", "saveToXMLFile",
            "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad(savegame)
    local spec = self[SPEC]
    spec.storedCord = findInVehicle(self, "mainsCordStored")
    spec.plugPoint = findInVehicle(self, "mainsPlugPoint")
    spec.cordOutlet = findInVehicle(self, "mainsCableOutlet")
    spec.dirtyFlag = self:getNextDirtyFlag()
    M.appliances[self] = true
end

-- ----------------------------------------------------------
--                    STATE
-- ----------------------------------------------------------

--- The "Equipment needs power" setting.
function M.isPowerRequired()
    return ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER ~= false
end

function M.getHeld(player)
    return heldCords[player]
end

function M.getHolder(vehicle)
    local spec = vehicle[SPEC]
    return spec ~= nil and spec.holder or nil
end

function M.getOutlet(vehicle)
    local spec = vehicle[SPEC]
    return spec ~= nil and spec.outlet or nil
end

--- Mobile outlets can lose power without releasing the plug.
function M.getPoweredOutlet(vehicle)
    local outlet = M.getOutlet(vehicle)
    if outlet == nil then return end
    local state = outlet.adsPowerOutlet
    if (state.mobile == nil and state.generator == nil) or ADS_PowerOutlet.getIsPowered(outlet) then
        return outlet
    end
end

--- Place of the in-world point: the plug's cup.
function M.getPlugPoint(vehicle)
    local spec = vehicle[SPEC]
    return spec ~= nil and spec.plugPoint or nil
end

--- The plug is out of its cup or awaiting its network endpoint.
function M.getIsOut(vehicle)
    return vehicle ~= nil and activeCords[vehicle] == true
end

function M.blocksMovement(vehicle)
    if not M.getIsOut(vehicle) then return false end
    local spec = vehicle[SPEC]
    return spec.holder ~= nil or (spec.pendingId ~= nil and not spec.pendingIsOutlet)
end

--- An appliance that works only on mains can run now.
function M.getIsPowered(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec == nil or not hasNode(spec.plugPoint) or not M.isPowerRequired() or M.getPoweredOutlet(vehicle) ~= nil
end

function M.getCanBePickedUp(self, superFunc, player)
    if M.blocksMovement(self) then return false end
    return superFunc(self, player)
end

function M.getIsEnterable(self, superFunc, ...)
    if M.blocksMovement(self) then return false end
    return superFunc(self, ...)
end

-- ----------------------------------------------------------
--                    PLUG AND CORD (CLIENT)
-- ----------------------------------------------------------

local function releasePlug(vehicle)
    local spec = vehicle[SPEC]
    if spec.plugModel ~= nil then
        delete(spec.plugModel)
        spec.plugModel, spec.plugCable = nil, nil
    end
    if spec.plugRequest ~= nil then
        g_i3DManager:releaseSharedI3DFile(spec.plugRequest)
        spec.plugRequest = nil
    end
end

-- The free plug is the outlet's own model, loaded when it is first taken.
local function loadPlug(vehicle, spec)
    if spec.plugModel ~= nil or not hasNode(spec.storedCord) then return end
    local root, request = g_i3DManager:loadSharedI3DFile(MOD_DIRECTORY .. PLUG_FILE, false, false)
    spec.plugRequest = request
    if root == nil or root == 0 then return end
    spec.plugModel = getChildAt(root, 0)
    -- Placed in world space: not a child of the appliance, a moving physics body.
    link(getRootNode(), spec.plugModel)
    delete(root)
    spec.plugCable = findNodeByName(spec.plugModel, "cableAttach")
    setVisibility(spec.plugModel, false)
end

-- The cord ends at the plug in the outlet, or at the one in the hand.
local function getCordEnd(spec)
    if spec.outlet ~= nil then return ADS_PowerOutlet.getPlugCableNode(spec.outlet) end
    return spec.plugPlaced and spec.plugCable or nil
end

local function createCord(vehicle, spec)
    if not hasNode(spec.cordOutlet) then return end
    local tools = ADS_Config.HAND_TOOLS
    local guide = vehicle.typeName == CHARGER_CART and tools.MOBILE_CHARGER.CASE_GUIDE
        or vehicle.typeName == COMPRESSOR_CART and tools.AIR_GUN.CASE_GUIDE
    spec.cord = ADS_Cables.createCable({
        kind = ADS_Cables.KIND.ROPE,
        adaptive = true,
        guide = guide, guideRoot = guide and (vehicle.rootNode or vehicle.components[1].node),
        sideOutlet = true,
        length = config().CABLE_LENGTH_M,
        color = CORD_COLOR,
        startLeadLength = CORD_LEAD_M,
        endLeadLength = CORD_LEAD_M,
        getStart = function()
            if not vehicle.isDeleted and hasNode(spec.cordOutlet) then return getWorldTranslation(spec.cordOutlet) end
        end,
        getStartDirection = function()
            if hasNode(spec.cordOutlet) then return localDirectionToWorld(spec.cordOutlet, 0, 0, 1) end
        end,
        getEnd = function()
            local node = getCordEnd(spec)
            if hasNode(node) then return getWorldTranslation(node) end
        end,
        getEndDirection = function()
            local node = getCordEnd(spec)
            if hasNode(node) then return localDirectionToWorld(node, 0, 0, 1) end
        end,
        getFloorIgnoreObjects = function() return vehicle, ADS_PowerOutlet.getSocketOwner(spec.outlet) or spec.holder end
    })
end

-- The plug follows the animated hand or the camera while it is carried. Call it
-- after the player has moved: a pose of the previous frame shakes in the hand.
local function updateHeldPlug(spec)
    if not hasNode(spec.plugModel) then return end
    local x, y, z, rotationNode
    if spec.holder ~= nil then x, y, z, rotationNode = ADS_PowerOutletView.getHandPose(spec.holder) end
    spec.plugPlaced = x ~= nil
    if x ~= nil then
        setWorldTranslation(spec.plugModel, x, y, z)
        setWorldRotation(spec.plugModel, getWorldRotation(rotationNode))
    end
    setVisibility(spec.plugModel, x ~= nil)
end

local function refreshView(vehicle)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle[SPEC]
    local isOut = spec.holder ~= nil or spec.outlet ~= nil
    if hasNode(spec.storedCord) then setVisibility(spec.storedCord, not isOut) end
    if spec.holder ~= nil then loadPlug(vehicle, spec) end
    updateHeldPlug(spec)
    if spec.cord ~= nil then
        ADS_Cables.deleteCable(spec.cord)
        spec.cord = nil
    end
    if isOut then createCord(vehicle, spec) end
    vehicle:raiseActive() -- wakes the display of the charger
end

local function getCharger(vehicle)
    if vehicle[CHARGER_SPEC] then return ADS_MobileCharger end
    if ADS_PumpBattery.getSpec(vehicle) then return ADS_PumpBattery end
end

local function applyRecharge(vehicle, spec, charger, requested, poweredUntil, fallbackHours)
    local previous = spec.chargeSince
    spec.chargeSince = requested
    local hours = poweredUntil and previous and (poweredUntil - previous) / 3600000 or fallbackHours
    if hours and hours > 0 then
        spec.fullAtMs = charger.rechargeServer(vehicle, hours, previous, poweredUntil) or spec.fullAtMs
    end
end

-- Absolute mission time avoids applying the last time scale to the whole
-- interval. Outside a live environment keep the existing timer fallback.
function M.flushCharge(vehicle, now, fallbackHours)
    local charger = getCharger(vehicle)
    if charger == nil then return end
    local spec = vehicle[SPEC]
    -- A manual settlement (unplug, transfer or host reading) includes
    -- pending clamp output. Periodic cord checks leave its own timer alone.
    local manual = now == nil and fallbackHours == nil
    if vehicle[CHARGER_SPEC] and manual then ADS_MobileCharger.flushOutput(vehicle) end
    now = now or (ADS_RoomProbe and ADS_RoomProbe.gameTimeMs())
    local outlet = M.getPoweredOutlet(vehicle)
    if spec.mobileSupply == false then outlet = nil end
    if outlet == nil then
        spec.chargeSince = now
        return
    end
    local poweredUntil = now
    local generator = outlet.adsPowerOutlet.generator and ADS_DieselGenerator
    if generator and now then
        poweredUntil = generator.settlePowerUntil(outlet, now, false, manual)
    end
    applyRecharge(vehicle, spec, charger, now, poweredUntil, fallbackHours)
end

--- The battery was full before this draw. Preserve the generator's old cutoff
--- and start the next interval at the draw, even when the outlet is grid or Daily.
function M.closeDispenserCharge(vehicle)
    if M.getOutlet(vehicle) then M.flushCharge(vehicle) end
end

--- Mobile sources have no grid account. Settle their connected chargers before
--- changing the power setting or serializing the generator's fuel tank.
function M.flushOffGridChargers()
    for vehicle in pairs(activeCords) do
        local outlet = vehicle[SPEC].outlet
        if vehicle.isServer and outlet ~= nil and getCharger(vehicle) then
            local state = outlet.adsPowerOutlet
            if state.mobile or state.generator then M.flushCharge(vehicle) end
        end
    end
end

--- Every peer: the plug is with a player, in an outlet, or stowed (both nil).
--- A client keeps the network ID of an end that has not arrived yet.
function M.setEnds(vehicle, holder, outlet, pendingId, pendingIsOutlet, pendingSlot, pendingBank)
    local spec = vehicle[SPEC]
    if spec.holder ~= nil and heldCords[spec.holder] == vehicle then heldCords[spec.holder] = nil end
    local previousOutlet = spec.outlet
    if vehicle.isServer and previousOutlet ~= outlet then
        if outlet and getCharger(vehicle) and ADS_DieselGenerator then
            -- The new charger cannot draw power before occupying its socket.
            ADS_DieselGenerator.settlePowerUntil(outlet, nil, false, true)
        end
        if previousOutlet ~= nil then
            spec.closingSupply = true
            if vehicle.adsWallHeater then
                ADS_WallHeater.flushElectricity(vehicle)
                ADS_WallHeater.resetGeneratorMeter(vehicle)
            end
            M.flushCharge(vehicle)
            if ADS_Electricity then ADS_Electricity.disconnect(vehicle) end
            spec.closingSupply = nil
        elseif vehicle[CHARGER_SPEC] then
            ADS_MobileCharger.flushOutput(vehicle)
        end
    end
    spec.holder, spec.outlet = holder, outlet
    spec.pendingId, spec.pendingIsOutlet, spec.pendingSlot = pendingId, pendingIsOutlet, pendingSlot
    spec.pendingBank = pendingBank
    if holder ~= nil then heldCords[holder] = vehicle end
    activeCords[vehicle] = (holder ~= nil or outlet ~= nil or pendingId ~= nil) and true or nil
    if previousOutlet ~= outlet then
        if previousOutlet ~= nil then ADS_PowerOutlet.setAppliance(previousOutlet, nil, vehicle) end
        if outlet ~= nil then ADS_PowerOutlet.setAppliance(outlet, vehicle) end
        if vehicle.isServer then
            spec.mobileSupply = nil
            if outlet and outlet.adsPowerOutlet.mobile then
                spec.mobileSupply = ADS_PowerOutlet.getIsPowered(outlet)
            end
            local grid = outlet and ADS_Electricity and ADS_Electricity.connect(vehicle, outlet)
            if getCharger(vehicle) then
                spec.chargeSince = outlet and ADS_RoomProbe and ADS_RoomProbe.gameTimeMs()
                spec.connectedAtMs = spec.chargeSince
                spec.fullAtMs = nil
                M.refreshChargeIndicator(vehicle)
            elseif vehicle.adsWallHeater then
                if not vehicle.isDeleting and not vehicle.isDeleted then ADS_PortableHeater.refresh(vehicle) end
            elseif outlet then
                M.onSupplyRestored(vehicle)
                if grid then ADS_Electricity.setLoad(vehicle, M.getToolLoadKW(vehicle)) end
            end
        end
    end
    if not vehicle.isDeleted and not vehicle.isDeleting then refreshView(vehicle)
    elseif spec.cord ~= nil then
        ADS_Cables.deleteCable(spec.cord)
        spec.cord = nil
    end
end

local function setEndsServer(vehicle, holder, outlet)
    M.setEnds(vehicle, holder, outlet)
    vehicle:raiseDirtyFlags(vehicle[SPEC].dirtyFlag)
    vehicle:raiseActive()
end

--- Grid intervals have just been settled. Release the endpoints immediately
--- so a time skip before the next cord check cannot add another grid charge.
function M.stowAllServer()
    savedOutlets = {}
    for vehicle in pairs(activeCords) do
        if vehicle.isServer then setEndsServer(vehicle, nil, nil) end
    end
end

--- The outlet is being removed: the cord goes back on every peer.
function M.onOutletRemoved(vehicle, outlet)
    if M.getOutlet(vehicle) ~= outlet then return end
    if vehicle.isServer then setEndsServer(vehicle, nil, nil) else M.setEnds(vehicle, nil, nil) end
end

local function canRequest(vehicle, player, action, outlet, preview)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil or player == nil or ADS_PowerOutlet == nil or vehicle.isDeleted or vehicle.isDeleting
        or not hasNode(spec.plugPoint) or not hasNode(spec.cordOutlet) or spec.pendingId ~= nil
        or not vehicle:getIsSynchronized() then return false end
    if action == "plug" then
        local canConnect = preview and ADS_PowerOutlet.canPreviewApplianceConnection or ADS_PowerOutlet.canConnectAppliance
        return M.isPowerRequired() and spec.holder == player and ADS_PowerOutlet.canHoldLead(player)
            and canConnect(outlet, player)
            and ADS_PowerOutlet.canFeedAppliance(outlet, vehicle, spec.cordOutlet, config().CABLE_LENGTH_M)
    elseif action == "unplug" and outlet ~= nil then
        local canUse = preview and ADS_PowerOutlet.canPreviewSocket or ADS_PowerOutlet.canUseSocket
        return spec.outlet == outlet and canUse(outlet, player)
    end
    if not ADS_PowerOutlet.isInReach(vehicle, player, spec.plugPoint) then return false end
    if action == "take" then
        return M.isPowerRequired() and spec.holder == nil and spec.outlet == nil
            and heldCords[player] == nil and ADS_PowerOutlet.getHeldOutlet(player) == nil
            and ADS_PowerOutlet.canHoldLead(player)
            and not (vehicle.getIsControlled ~= nil and vehicle:getIsControlled())
    elseif action == "store" then
        return spec.holder == player
    end
    return action == "unplug" and spec.outlet ~= nil
end

--- Actions: take / store at the appliance, plug at a free outlet, unplug at
--- either end (without outlet: at the appliance). Unplugging stows the cord.
function M.canRequest(vehicle, player, action, outlet)
    return canRequest(vehicle, player, action, outlet, false)
end

function M.canPreviewRequest(vehicle, player, action, outlet)
    local state = outlet and outlet.adsPowerOutlet
    return state ~= nil and (state.exterior or state.mobile ~= nil) and (action == "plug" or action == "unplug")
        and canRequest(vehicle, player, action, outlet, true)
end

-- Only confirmed actions on the host and live changes on clients are heard.
local function playInteraction(vehicle, previousHolder)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() or ADS_Audio == nil then return end
    local spec = vehicle[SPEC]
    if spec.holder ~= nil and spec.holder == g_localPlayer and previousHolder ~= spec.holder then
        ADS_Audio.play2D("ui.toolCase.take")
    elseif previousHolder ~= nil and spec.outlet ~= nil then
        ADS_PowerOutlet.playPlugSound(spec.outlet)
    end
end

function M.requestServer(vehicle, player, action, outlet)
    if vehicle == nil or not vehicle.isServer
        or not M.canRequest(vehicle, player, action, outlet) then return false end
    local previousHolder = vehicle[SPEC].holder
    if action == "take" then
        setEndsServer(vehicle, player, nil)
    elseif action == "plug" then
        setEndsServer(vehicle, nil, outlet)
    else
        setEndsServer(vehicle, nil, nil)
    end
    playInteraction(vehicle, previousHolder)
    return true
end

function M.request(vehicle, action, outlet)
    if not M.canRequest(vehicle, g_localPlayer, action, outlet) then return false end
    if vehicle.isServer then
        M.requestServer(vehicle, g_localPlayer, action, outlet)
    else
        ADS_MobileChargerEvent.sendRequest(vehicle, action, outlet)
    end
    if (action == "store" or action == "unplug") and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.toolCase.return")
    end
    return true
end

local function canKeepPlugged(vehicle, outlet, node)
    if not hasNode(node) then return false end
    return ADS_PowerOutlet.canFeedAppliance(outlet, vehicle, node, config().CABLE_LENGTH_M, true)
end

local function isCordValid(vehicle, spec)
    if spec.outlet ~= nil then return canKeepPlugged(vehicle, spec.outlet, spec.cordOutlet) end
    local length = config().CABLE_LENGTH_M
    return ADS_PowerOutlet.canHoldLead(spec.holder)
        and ADS_PowerOutlet.isInReach(vehicle, spec.holder, spec.cordOutlet, length)
end

--- Fuel is already settled for both sockets. Commit each pump charger's share
--- without calling back into the generator or revisiting its current load.
function M.applyGeneratorCharge(outlet, now, poweredUntil)
    local vehicle = outlet.adsPowerOutlet.appliance
    if not ADS_PumpBattery.getSpec(vehicle) or not M.isPowerRequired() then return end
    local spec = vehicle[SPEC]
    if spec == nil or spec.outlet ~= outlet or spec.chargeSince == nil or spec.chargeSince >= now then return end
    local valid, overstretched = isCordValid(vehicle, spec)
    if valid or overstretched or spec.closingSupply then
        applyRecharge(vehicle, spec, ADS_PumpBattery, now, poweredUntil)
    end
end

--- Split the generator interval at full charge, preserving any other DC
--- output (the MC-60 can simultaneously supply a vehicle).
function M.getBatteryLoadKW(amps, kwPerAmp, current, remaining, hours, previous, chargeSince, fullAtMs)
    local load = amps * kwPerAmp
    if previous and hours and hours > 0 and current > 0 then
        -- The cord can be ahead of or behind the last fuel reading. Reuse
        -- the accepted charge's end time if the cord already settled it.
        local duration
        if remaining > 0 and chargeSince then
            duration = (chargeSince - previous) / 3600000 + remaining / current
        elseif remaining == 0 and fullAtMs and fullAtMs > previous then
            duration = (fullAtMs - previous) / 3600000
        end
        if duration and (duration < hours or remaining == 0) then
            local drop = current * kwPerAmp
            if duration <= 0 then return load, load - drop end
            if duration >= hours then return load, load + drop end
            return load, remaining > 0 and load or load + drop, duration, drop
        end
    end
    return load
end

--- Server demand at this particular socket. The spawned tool stays with
--- its original holder even while the player has it in hand.
function M.getLoadKW(vehicle, outlet, hours, previous)
    local spec = vehicle[SPEC]
    if not vehicle.isServer or spec == nil or outlet == nil or spec.outlet ~= outlet
        or not M.isPowerRequired() or not ADS_PowerOutlet.getIsPowered(outlet) then return 0 end
    local valid, overstretched = isCordValid(vehicle, spec)
    local charger = getCharger(vehicle)
    if not valid and not (charger and hours and hours > 0 and (overstretched or spec.closingSupply)) then return 0 end
    if charger then
        -- A late plug without a fuel reading has no history for the old
        -- appliance. Keep the existing sample for that one mixed interval.
        if previous and spec.connectedAtMs and previous < spec.connectedAtMs then previous = nil end
        local load, initial, cut, drop = charger.getMainsLoadKW(vehicle, hours, previous, spec.chargeSince, spec.fullAtMs)
        -- setEnds settles the elapsed charge before disconnecting. A stretched
        -- cord draws nothing now, even when the generator reads it first.
        if not valid then return 0, initial or load, cut, drop end
        return load, initial, cut, drop
    end
    if vehicle.adsWallHeater ~= nil then return ADS_WallHeater.getLoadKW(vehicle, hours) end
    -- The second tool result is a deadline, not a generator average.
    return (M.getToolLoadKW(vehicle))
end

local function getTetheredTool(vehicle)
    local holders = vehicle.spec_handToolHolders
    local holder = holders and holders.handToolHolders and holders.handToolHolders[1]
    local tool = holder and holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted or tool.isDeleting or tool.spec_tethered == nil
        or tool.spec_tethered.attachedHolder ~= holder then return end
    return tool
end

--- Server edges also reach dormant trolleys. No per-frame LED polling.
function M.refreshChargeIndicator(vehicle)
    if ADS_PumpBattery.getSpec(vehicle) then
        ADS_PumpBattery.setChargeSupply(vehicle, M.isPowerRequired() and M.getPoweredOutlet(vehicle) ~= nil)
    end
end

function M.onSupplyRestored(vehicle)
    if ADS_PumpBattery.getSpec(vehicle) then return end
    local tool = getTetheredTool(vehicle)
    if tool then adsHandTools.startCompressorRefill(tool) end
end

--- One demand rule for both the generator and the grid's trigger edges.
function M.getToolLoadKW(vehicle)
    -- A DC gun draws from storage. Only the charger bills the outlet.
    if ADS_PumpBattery.getSpec(vehicle) then return 0 end
    local tool = getTetheredTool(vehicle)
    if not tool then return 0 end
    local C = config()
    local running, refillUntil = adsHandTools.isCompressorRunning(tool)
    if running then return C.COMPRESSOR_KW, refillUntil end
    local gun = tool[ADS_OilBarrels.GUN_SPEC]
    if gun == nil or not gun.isPouring or gun.pourStationSource or gun.isWastePickup then return 0 end
    if gun.wastePump ~= nil then
        -- Gravity collection and a station sucking from the cart use no cart power.
        if not gun.wasteTaking and g_time < gun.wastePump.expiresAt and ADS_PushCart.getGunCarrier(tool) == vehicle then
            return C.DRAIN_PUMP_KW, gun.wastePump.expiresAt
        end
    elseif ADS_OilBarrels.getGunTrolley(tool) == vehicle then
        return C.DISPENSER_KW
    end
    return 0
end

local function resolveEnd(vehicle, id, isOutlet, slot, isBank)
    if isOutlet then
        local object = ADS_PowerOutlet.resolveSocketReference(id, slot, isBank)
        local owner = ADS_PowerOutlet.getSocketOwner(object)
        if owner == nil or owner.isDeleted then return false end
        -- Appliance streams arrive independently. A delayed reference must
        -- not overwrite the plug that already occupies this socket.
        local occupant = object.adsPowerOutlet.appliance
        if occupant ~= nil and occupant ~= vehicle then return false end
        M.setEnds(vehicle, nil, object)
    else
        local object = NetworkUtil.getObject(id)
        if object == nil or object.isDeleted then return false end
        if heldCords[object] ~= nil and heldCords[object] ~= vehicle then return false end
        M.setEnds(vehicle, object, nil)
    end
    return true
end

-- Placeables, the Daily and the appliance load in any order: reconnect by the
-- saved ID once the mission runs, or leave the cord on its hooks.
local function restoreConnection(vehicle, saved)
    local spec = vehicle[SPEC]
    if not M.isPowerRequired() or spec.outlet ~= nil or spec.holder ~= nil then return end
    for outlet in pairs(ADS_PowerOutlet.outlets) do
        if ADS_PowerOutlet.getSocketSlot(outlet) == saved.slot
            and ADS_PowerOutlet.getSocketOwner(outlet):getUniqueId() == saved.id then
            if ADS_PowerOutlet.isFree(outlet)
                and canKeepPlugged(vehicle, outlet, spec.cordOutlet) then
                setEndsServer(vehicle, nil, outlet)
            end
            return
        end
    end
end

local function updateMobileSupply(vehicle, spec, now)
    if spec.mobileSupply == nil then return false end
    local powered = ADS_PowerOutlet.getIsPowered(spec.outlet)
    if spec.mobileSupply == powered then return false end
    spec.mobileSupply = powered
    if getCharger(vehicle) then
        M.refreshChargeIndicator(vehicle)
        -- Begin the next charging interval at the first powered sample.
        spec.chargeSince = now
    elseif powered then
        M.onSupplyRestored(vehicle)
    end
    vehicle:raiseActive()
    return true
end

--- Central update (ADS_Main, before the cables): moves the carried plugs every
--- frame; on a timer checks the ends of every cord that is out and feeds the
--- plugged-in appliances in mission time.
function M.update(dt)
    for _, vehicle in pairs(heldCords) do updateHeldPlug(vehicle[SPEC]) end
    if next(activeCords) == nil and next(savedOutlets) == nil then
        elapsedMs = 0
        return
    end
    local interval = config().CHECK_INTERVAL_MS
    elapsedMs = elapsedMs + dt
    if elapsedMs < interval then return end
    local elapsed = elapsedMs
    local now = ADS_RoomProbe and ADS_RoomProbe.gameTimeMs()
    -- On the mission clock only the scheduling remainder carries over.
    -- The fallback accounts for the complete timer interval directly.
    elapsedMs = now and elapsedMs % interval or 0

    if next(savedOutlets) ~= nil and g_currentMission.isMissionStarted then
        for vehicle, saved in pairs(savedOutlets) do restoreConnection(vehicle, saved) end
        savedOutlets = {}
    end
    local fallbackHours = not now and elapsed * (g_currentMission.missionInfo.timeScale or 1) / 3600000 or nil
    for vehicle in pairs(activeCords) do
        local spec = vehicle[SPEC]
        if not vehicle.isServer then
            if spec.pendingId ~= nil then
                resolveEnd(vehicle, spec.pendingId, spec.pendingIsOutlet, spec.pendingSlot, spec.pendingBank)
            end
        elseif not M.isPowerRequired() or not isCordValid(vehicle, spec) then
            setEndsServer(vehicle, nil, nil)
        else
            local supplyChanged = updateMobileSupply(vehicle, spec, now)
            if getCharger(vehicle) then
                if not supplyChanged then M.flushCharge(vehicle, now, fallbackHours) end
            elseif ADS_Electricity then
                ADS_Electricity.checkDeadline(vehicle, now)
            end
        end
    end
end

-- ----------------------------------------------------------
--                    LIFECYCLE, SAVEGAME AND NETWORK
-- ----------------------------------------------------------

function M:onDelete()
    M.appliances[self] = nil
    savedOutlets[self] = nil
    if self[SPEC] == nil then return end
    if activeCords[self] then M.setEnds(self, nil, nil) end
    releasePlug(self)
end

function M:onPostLoad(savegame)
    if savegame == nil or not self.isServer or savegame.resetVehicles then return end
    local key = savegame.key .. SAVE_KEY
    local id = savegame.xmlFile:getValue(key .. "#outletUniqueId")
    if id ~= nil and id ~= "" then
        local slot = savegame.xmlFile:getValue(key .. "#outletSocket")
        -- Restore only an exact owner/slot match, never fall back to a
        -- single-socket connection when the slot is missing on this model.
        savedOutlets[self] = {id = id, slot = slot}
    end
end

function M:saveToXMLFile(xmlFile, key)
    local outlet = self[SPEC].outlet
    local saved = savedOutlets[self]
    local slot, id
    if outlet ~= nil then
        slot = ADS_PowerOutlet.getSocketSlot(outlet)
        id = ADS_PowerOutlet.getSocketOwner(outlet):getUniqueId()
    elseif saved ~= nil then
        slot, id = saved.slot, saved.id
    end
    if id == nil or id == "" then return end
    xmlFile:setValue(key .. "#outletUniqueId", id)
    if slot ~= nil then xmlFile:setValue(key .. "#outletSocket", slot) end
end

local function writeEnds(streamId, spec)
    local endpoint = spec.outlet or spec.holder
    if streamWriteBool(streamId, endpoint ~= nil) then
        if streamWriteBool(streamId, spec.outlet ~= nil) then
            ADS_PowerOutlet.writeSocketReference(streamId, endpoint)
        else
            NetworkUtil.writeNodeObject(streamId, endpoint)
        end
    end
end

local function readEnds(vehicle, streamId)
    if not streamReadBool(streamId) then
        if activeCords[vehicle] then M.setEnds(vehicle, nil, nil) end
        return
    end
    local isOutlet = streamReadBool(streamId)
    local id, slot, isBank
    if isOutlet then
        id, slot, isBank = ADS_PowerOutlet.readSocketReferenceId(streamId)
    else
        id = NetworkUtil.readNodeObjectId(streamId)
    end
    if not resolveEnd(vehicle, id, isOutlet, slot, isBank) then
        M.setEnds(vehicle, nil, nil, id, isOutlet, slot, isBank)
    end
end

function M:onWriteStream(streamId, connection)
    if not connection:getIsServer() then writeEnds(streamId, self[SPEC]) end
end

function M:onReadStream(streamId, connection)
    if connection:getIsServer() then readEnds(self, streamId) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then writeEnds(streamId, spec) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        local previousHolder = self[SPEC].holder
        readEnds(self, streamId)
        playInteraction(self, previousHolder)
    end
end
