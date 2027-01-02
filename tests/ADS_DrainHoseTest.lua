-- Captive hose lifecycle through the request, async loading, real field drain
-- and initial network stream. No fluid may be created by taking or switching.
g_currentModName, g_currentModDirectory, g_time = "ADS_TEST", "", 0
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
local stock, captured, spills, active = 10, 0, 0, false
local allowed, running, receiver = true, false, true
local offset = {0, 1, 0}
local player = {rootNode = 2, farmId = 1,
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getCanPickupHandTool = function() return true end,
    getHeldHandTool = function(self) return self.held end,
    getIsHoldingHandTool = function(self) return self.held ~= nil end,
    setCurrentHandTool = function(self, tool) self.held = tool; tool:onHeldStart() end,
    getLookRay = function() return 0, 1.6, 0, 0, 0, -1 end}
local vehicle = {isServer = true, rootNode = 1, spec_AdvancedDamageSystem = {}}
local drum = {}
g_localPlayer, g_server = player, {}
g_currentMission = {connectionsToPlayer = {}}
ADS_VehicleProfile = {getHasDrainHose = function(_, key) return key == "motorOil" end}
ADS_Consumables = {
    isConsumableApplicable = function(_, key) return key == "motorOil" end,
    getFluidRoomLiters = function() return 10 - stock, 10, stock / 10 end,
    drainFluid = function(_, _, amount, collect)
        assert(collect == false, "hose bypasses automatic drum spawning")
        local taken = math.min(amount or stock, stock)
        stock = stock - taken
        return taken > 0, taken
    end}
local approach = {2, 1, 0}
ADS_ServicePoints = {
    DRAIN_KEYS = {"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"},
    getDrainInteractionOffset = function() return offset, approach end,
    getDrainOutletOffset = function() return offset end,
    getDrainPosition = function() return 0, 1, 0 end,
    getOffsetPosition = function(_, point) return unpack(point) end,
    isDrainWithinReach = function(_, point) assert(point == approach) return true end,
    canAccess = function() return allowed end,
    getDrainVehicleBlockKey = function() return running and "engineRunning" or nil end,
    getDrainBlockKey = function() return "ratchetRequired" end}
getWorldTranslation = function() return 0, 0, 0 end
local modelPosition, modelDirection, modelUp
local modelNodes = {drainOutlet = 3, drainHoseEnd = 4, capPivot = 5, capTether = 6, hoseAttach = 7}
I3DUtil = {indexToObject = function(_, name) return assert(modelNodes[name]) end}
getTranslation = function(node)
    if node == 3 then return 0.001, 0, 0.083 end
    return 0, 0, 0
end
getParent = function() return 0 end
worldToLocal = function(_, x, y, z) return x, y, z end
worldDirectionToLocal = function(_, x, y, z) return x, y, z end
ADS_ConsumableActionEvent = {refreshDialogs = function() end}
ADS_EffectSyncEvent = {send = function(_, _, _, liters, token)
    active, spills = token > 0, liters
end}
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16, DYNAMIC_OBJECT = 32}
raycastAll = function() end
getTerrainHeightAtWorldPos = function() return 0 end
local aimedDrum
ADS_DrumBung = {getSocket = function(pallet, index) return pallet and pallet.sockets[index] or nil end, hold = function(pallet, socket) pallet.held = socket end,
    turnToSide = function(x, z, side) assert(side == ADS_Config.HAND_TOOLS.DRUM_BUNG.HOSE.SIDE); return z, -x end}
ADS_OilDrainCart = {
    getWasteDrumAt = function(actor, shape) if shape == 11 and aimedDrum then return aimedDrum, 2 end end,
    findStreamReceiver = function() return nil end,
    findWasteStreamReceiver = function(x, y, z)
        assert(math.abs(x) < 0.5 and y > 0 and z < 0, "flow follows the held outlet in front of the player")
        if receiver then return drum, 0.3, 2 end
    end,
    collectStreamServer = function(target, key, amount, index)
        assert(target == drum and key == "motorOil" and index == 2, "collect the selected drum only")
        captured = captured + amount
        return amount
    end}
dofile("scripts/items/ADS_DrainHose.lua")
dofile("scripts/core/ADS_FieldDrain.lua")
dofile("scripts/events/ADS_DrainHoseEvent.lua")
local M = ADS_DrainHose
local specName = "spec_ADS_TEST.adsDrainHose"
local callback, arguments, loaded
HandToolLoadingState = {OK = 1}
HandToolLoadingData = {new = function()
    return {setFilename = function() end, setOwnerFarmId = function() end,
        setIsSaved = function() end, setCanBeDropped = function() end,
        setIsRegistered = function() end,
        load = function(_, fn, target, args) callback, arguments = fn, args end}
end}
local function completeLoad(client)
    local tool = setmetatable({isServer = true, isClient = client, components = {},
        getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = function(self) self.dirty = (self.dirty or 0) + 1 end,
        getIsHeld = function(self) return player.held == self end,
        getCarryingPlayer = function(self) return self.carrier end,
        setHolder = function(self, holder) self.carrier = holder end,
        register = function(self) assert(self.carrier == player); self.registered = true end,
        raiseActive = function() end,
        getIsSynchronized = function() return true end,
        delete = function(self)
            if not self.isDeleted then M.onDelete(self); self.isDeleted = true end
            if player.held == self then player.held = nil end
        end}, {__index = M})
    tool:onLoad()
    callback(nil, tool, HandToolLoadingState.OK, arguments)
    loaded = tool
    return tool
end

assert(M.hasHose(vehicle, "motorOil") and not M.hasHose(vehicle, "coolant"))
assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
assert(M.isDetachedOrPending(vehicle, "motorOil") and not M.isDetachedOrPending(vehicle, "coolant"))
assert(not M.handleRequestServer(vehicle, "motorOil", "take", player), "pending take reserves its hose")
local hose = completeLoad()
assert(hose.registered and player.held == hose and stock == 10)
assert(not M.handleRequestServer(vehicle, "motorOil", "toggle", {}), "another player cannot operate it")
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
assert(active and stock == 10, "opening starts the flow without an instant drain")
ADS_FieldDrain.updateServer(100)
assert(stock == 10, "the hose rises before the first liquid leaves it")
hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
ADS_FieldDrain.updateServer(1000)
assert(stock < 10 and captured > 0 and spills == 0, "real field flow fills the waste drum")
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
local retained = stock
ADS_FieldDrain.updateServer(1000)
assert(stock == retained and not active, "closing retains remaining vehicle fluid")
assert(M.isDetachedOrPending(vehicle, "motorOil"), "a closed hose remains detached while held")

-- Initial state includes the current aim for late joiners.
local wire, cursor = {}, 0
NetworkUtil = {
    writeNodeObject = function(_, object) wire[#wire + 1] = object end,
    readNodeObjectId = function() cursor = cursor + 1; return wire[cursor] end,
    getObject = function(id) return id end}
streamWriteString = function(_, value) wire[#wire + 1] = value end
streamReadString = function() cursor = cursor + 1; return wire[cursor] end
streamWriteBool = function(_, value) wire[#wire + 1] = value; return value end
streamReadBool = streamReadString
streamWriteFloat32, streamWriteUInt16 = streamWriteString, streamWriteString
streamReadFloat32, streamReadUInt16 = streamReadString, streamReadString
NetworkUtil.readNodeObject = NetworkUtil.readNodeObjectId
hose:onUpdate(1)
hose:onWriteStream(0, {})
assert(#wire == 3 and wire[1] == vehicle and wire[2] == "motorOil" and not wire[3])
local remote = setmetatable({components = {}, raiseActive = function() end}, {__index = M})
remote.getNextDirtyFlag = hose.getNextDirtyFlag
remote:onLoad()
remote:onReadStream(0, {})
assert(cursor == #wire and remote[specName].key == "motorOil")
remote[specName].equipPending = false
remote.getCarryingPlayer = function() end
remote:onUpdate(0)
assert(M.getTool(vehicle, "motorOil") ~= nil, "late join resolves vehicle identity")
remote:onDelete()

assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
running = true
ADS_FieldDrain.updateServer(200)
assert(stock == retained and not active, "engine start stops draining before consumption")
running = false
assert(M.handleRequestServer(vehicle, "motorOil", "return", player))
assert(M.getTool(vehicle, "motorOil") == nil and player.held == nil)
assert(not M.isDetachedOrPending(vehicle, "motorOil"), "returning the hose releases the drain point")

assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
allowed = false
local refused = completeLoad()
assert(refused.isDeleted and not refused.registered, "async completion rechecks access")
allowed = true
assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
hose = completeLoad()
receiver = false
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
ADS_FieldDrain.updateServer(1000)
assert(spills > 0, "uncaught fluid uses the existing spill path")
player.held = nil
hose:onUpdate(200)
assert(hose.isDeleted and not active, "switching tools closes and returns a captive hose")

-- R is routed through the existing player interaction. A held key sends one
-- return request while waiting for a multiplayer response.
assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
hose = completeLoad()
assert(M.getReturnBlockKey(hose, player) == nil)
local send = ADS_DrainHoseEvent.send
local requests = 0
ADS_DrainHoseEvent.send = function(target, key, action)
    assert(target == vehicle and key == "motorOil" and action == "return")
    requests = requests + 1
end
assert(M.handleReturnInput(player, 0) and requests == 0)
assert(M.handleReturnInput(player, 1))
assert(M.handleReturnInput(player, 1) and requests == 1)
ADS_DrainHoseEvent.send = send
assert(M.handleRequestServer(vehicle, "motorOil", "return", player))

-- Canister sounds are loaded for the hose, loop only during its real field
-- flow and stop both on closure and on return.
local sounds, loadedSamples, releasedSamples = {}, 0, 0
ADS_Audio = {
    loadToolSamples = function(tool)
        assert(tool.adsAudioToolKind == "canister")
        loadedSamples = loadedSamples + 1
    end,
    releaseToolSamples = function() releasedSamples = releasedSamples + 1 end,
    updateLoop = function(_, id, state) sounds[id] = state.active end
}
ADS_Cables = {KIND = {HOSE = "hose"}, createCable = function() return {} end, deleteCable = function() end}
local capX, capZ, keeperAngle, keeperLength
setTranslation = function(node, x, y, z)
    if node == modelNodes.drainHoseEnd then modelPosition = {x, y, z} end
    if node == modelNodes.capPivot then capX, capZ = x, z end
end
setDirection = function(_, x, y, z, ux, uy, uz)
    modelDirection, modelUp = {x, y, z}, {ux, uy, uz}
end
setVisibility = function() end
setRotation = function(node, _, angle)
    if node == modelNodes.capTether then keeperAngle = angle end
end
setScale = function(node, _, rise, length)
    if node == modelNodes.capTether then
        assert(rise > 0 and rise <= 1)
        keeperLength = length * 0.014
    end
end
local function checkKeeper()
    assert(math.abs(0.001 + keeperLength * math.sin(keeperAngle) - capX) < 1e-7)
    assert(math.abs(0.069 + keeperLength * math.cos(keeperAngle) - capZ) < 1e-7)
end
assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
hose = completeLoad(true)
assert(loadedSamples == 1)
local prompt, f1, changes, atKeeper = nil, nil, 0, false
InputAction = {ACTIVATE_HANDTOOL = "primary"}
g_i18n = {getText = function(_, key) return key end}
g_inputBinding = {setActionEventTextPriority = function() end,
    setActionEventText = function(_, id, text) assert(id == 38); f1, changes = text, changes + 1 end}
ADS_PlayerWorkshop = {STOCK_NAME_KEYS = {motorOil = "motor oil"}}
ADS_Consumables.getConsumableNameKey = function(owner, key, fallback)
    assert(owner == vehicle and key == "motorOil")
    return fallback
end
ADS_ServicePointHud = {isDrainHoseReturnFocused = function(tool) assert(tool == hose); return atKeeper end}
ADS_Hud = {showHandActionContext = function(...) prompt = {...} end}
hose.getIsActiveForInput = function() return true end
hose.addActionEvent = function() return true, 38 end
hose:onRegisterActionEvents()
hose:onUpdate(1)
assert(f1 == "ads_drain_hose_open" and prompt[1] == "motor oil" and prompt[3] == "primary" and prompt[4] == f1)
local previousChanges = changes
prompt = nil
hose:onUpdate(0)
assert(prompt and changes == previousChanges, "stable prompt does not rewrite F1")
atKeeper, prompt = true, nil
hose:onUpdate(0)
assert(not prompt and f1 == "ads_drain_hose_return")
atKeeper = false
local restingY = modelPosition[2]
checkKeeper()
assert(modelDirection[3] < 0, "the capped end points forward")
local distance = (-1.5 - modelPosition[3]) / modelDirection[3]
assert(math.abs(modelPosition[1] + modelDirection[1] * distance) < 1e-8
    and math.abs(modelPosition[2] + modelDirection[2] * distance - 1.6) < 1e-8,
    "the model axis points from its grip toward the crosshair ray")
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS / 2)
local halfwayY = modelPosition[2]
assert(f1 == "ads_drain_hose_close" and prompt[4] == f1)
checkKeeper()
assert(capZ > 0.091, "cap clears the threads before swinging aside")
assert(halfwayY > restingY and halfwayY < restingY + ADS_Config.SERVICE_POINTS.DRAIN_HOSE.POUR_LIFT_METERS,
    "the pouring grip rises smoothly")
hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS / 2)
assert(math.abs(modelPosition[2] - restingY - ADS_Config.SERVICE_POINTS.DRAIN_HOSE.POUR_LIFT_METERS) < 1e-8)
checkKeeper()
local ox, oy, oz = M.getOutletPosition(vehicle, "motorOil")
local fx, fy, fz = unpack(modelDirection)
local ux, uy, uz = unpack(modelUp)
local sx, sy, sz = uy*fz-uz*fy, uz*fx-ux*fz, ux*fy-uy*fx
assert(math.abs(ox - modelPosition[1] - sx*0.001 - fx*0.083) < 1e-8
    and math.abs(oy - modelPosition[2] - sy*0.001 - fy*0.083) < 1e-8
    and math.abs(oz - modelPosition[3] - sz*0.001 - fz*0.083) < 1e-8,
    "server collection matches the raised model outlet")
assert(sounds["tool.canister.pourOil"] == true)
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
assert(math.abs(modelPosition[2] - restingY) < 1e-8, "closing returns the grip to its resting height")
assert(sounds["tool.canister.pourOil"] == false, "closing stops the pour sound")
assert(f1 == "ads_drain_hose_open" and prompt[4] == f1)
ADS_ServicePointHud, ADS_Hud = nil, nil
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
hose:onUpdate(1)
assert(M.handleRequestServer(vehicle, "motorOil", "return", player))
assert(sounds["tool.canister.pourOil"] == false and releasedSamples == 1, "return releases the sound")
-- The pressure arc ends vertically above the point under the crosshair.
-- Check a low pan, a raised cart and a barrel with the real shared pose.
local aimDirection
player.getLookRay = function() return 0, 1.6, 0, unpack(aimDirection) end
for _, target in ipairs({{0, 0.1, -0.85}, {0.25, 0.6, -1}, {-0.2, 1, -0.7}}) do
    local dx, dy, dz = target[1], target[2] - 1.6, target[3]
    local distance = math.sqrt(dx*dx + dy*dy + dz*dz)
    aimDirection = {dx/distance, dy/distance, dz/distance}
    -- raycast callback supplies the hit distance after its coordinates.
    raycastAll = function(x, y, z, vx, vy, vz, maximum, callback, probe)
        if maximum == ADS_Config.SERVICE_POINTS.DRAIN_HOSE.AIM_MAX_DISTANCE then
            probe[callback](probe, 10, target[1], target[2], target[3], distance)
        end
    end
    assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
    hose = completeLoad(true)
    hose:onUpdate(1)
    assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
    hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
    local x, y, z, vx, vy, vz = M.getOutletPosition(vehicle, "motorOil")
    local pose = ADS_Config.SERVICE_POINTS.DRAIN_HOSE
    local travel = pose.EXIT_SPEED * pose.ARC_TIME
    local gravityDrop = 0.5 * ADS_Config.HAND_TOOLS.POUR_STREAM.GRAVITY * pose.ARC_TIME^2
    assert(math.abs(x + vx*travel - target[1]) < 1e-8
        and math.abs(z + vz*travel - target[3]) < 1e-8
        and math.abs(y + vy*travel - gravityDrop - target[2] - pose.POUR_CLEARANCE_METERS) < 1e-8,
        "the pressure arc and final fall align with the aimed container")
    assert(M.handleRequestServer(vehicle, "motorOil", "return", player))
end

-- Aimed at the side of a drum, the stream still ends in its open large bung.
do
    local bung = {{x = 0.1, y = 0.92, z = -1.2}}
    aimedDrum = {sockets = {nil, {node = bung}}}
    local worldTranslation = getWorldTranslation
    getWorldTranslation = function(node)
        if node == bung then return 0.1, 0.92, -1.2 end
        return worldTranslation(node)
    end
    raycastAll = function(_, _, _, _, _, _, maximum, callback, probe)
        if maximum == ADS_Config.SERVICE_POINTS.DRAIN_HOSE.AIM_MAX_DISTANCE then
            probe[callback](probe, 10, 0, 0.4, -0.9, 1.5, 0, 0, 1, 0, 11)
        end
    end
    assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
    hose = completeLoad(true)
    hose:onUpdate(1)
    assert(aimedDrum.held == nil, "a closed hose leaves the plug in")
    assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
    hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
    local x, _, z, vx, _, vz = M.getOutletPosition(vehicle, "motorOil")
    local travel = ADS_Config.SERVICE_POINTS.DRAIN_HOSE.EXIT_SPEED * ADS_Config.SERVICE_POINTS.DRAIN_HOSE.ARC_TIME
    assert(math.abs(x + vx * travel - 0.1) < 1e-8 and math.abs(z + vz * travel + 1.2) < 1e-8)
    assert(aimedDrum.held == aimedDrum.sockets[2])
    assert(x > 0.15, "the end stands to the right of the opening")
    assert(M.handleRequestServer(vehicle, "motorOil", "return", player))
    aimedDrum, getWorldTranslation = nil, worldTranslation
end

-- One stationary combine, one uninterrupted drain. The operator first fills
-- a drum, spills at two different points, then finishes back over the drum.
dofile("scripts/core/ADS_Puddles.lua")
local targetZ = -1
raycastAll = function(_, _, _, _, _, _, maximum, callback, probe)
    if maximum == ADS_Config.SERVICE_POINTS.DRAIN_HOSE.AIM_MAX_DISTANCE then
        probe[callback](probe, 10, 0, 0.1, targetZ, math.sqrt(1.5^2 + targetZ^2))
    end
end
local function aimAndDrain(z, overDrum)
    targetZ, receiver = z, overDrum
    local distance = math.sqrt(1.5^2 + z^2)
    aimDirection = {0, -1.5 / distance, z / distance}
    hose:onUpdate(ADS_Config.SERVICE_POINTS.DRAIN_HOSE.CAP_DURATION_MS)
    ADS_FieldDrain.updateServer(500)
end
stock = 10
assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
hose = completeLoad()
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
aimAndDrain(-1, true)
aimAndDrain(-1.7, false)
aimAndDrain(-0.7, false)
aimAndDrain(-1, true)
assert(M.handleRequestServer(vehicle, "motorOil", "toggle", player))
local stains = ADS_Puddles.getServerPuddles()
assert(#stains == 1 and math.abs(stains[1].liters - 1) < 1e-6, "only uncaught oil contributes to the stain")
assert(math.abs(stains[1].z + 1.7) < 1e-6, "the first spill anchors the stain even after moving back to a drum")
assert(M.handleRequestServer(vehicle, "motorOil", "return", player))

-- Separate owner, headless server and observer. Only the owner has a camera.
-- Exercise real event serialization, receiver selection and round pan geometry.
do
    dofile("scripts/items/ADS_OilDrainCart.lua")
    local pan, server = {isAddedToPhysics = true}, {getIsServer = function() return true end}
    local owner = {getIsServer = function() return false end}
    local observer = {getIsServer = owner.getIsServer}
    g_currentMission.connectionsToPlayer[owner] = player
    g_currentMission.accessHandler = {canPlayerAccess = function(_, target, who) return target == drum and who == player end}
    g_currentMission.getNodeObject = function(_, n) if n == 11 then return drum end end
    entityExists = function() return true end
    drum.getFillUnits = function() return {{}} end
    drum.sockets = {{node = 99}}
    getWorldTranslation = function(n)
        if n == 99 then return 0.1, 0.92, -1.2 end
        return 0, 0, 0
    end
    worldToLocal = function(n, x, y, z)
        if n == 88 then return (x - 1) / 0.242, y - 0.1, (z + 1.125) / 0.242 end
        return x, y, z
    end
    ADS_OilDrainCart.registerStreamReceiver(pan, 88, 89)
    ADS_BarrelPallet = {getWasteDrumCollider = function() return 11 end}
    ADS_UsedFluids = {
        isPurchasedPallet = function(v) return v == drum end,
        getStreamForConsumable = function() return "oil" end,
        getFillTypeIndex = function() return 1 end,
        addWasteToFillUnitServer = function(v, index, _, liters)
            assert(index == 1)
            v.liters = (v.liters or 0) + liters
            return liters
        end}
    raycastAll = function(x, y, z, dx, dy, dz, maximum, callback, probe)
        if maximum == ADS_Config.SERVICE_POINTS.DRAIN_HOSE.AIM_MAX_DISTANCE then
            if x < 0.5 then
                probe[callback](probe, 11, x, 0.4, -0.9, 1.5, 0, 0, 1, 0, 11)
            else
                probe[callback](probe, 88, x, 0.1, z + dz * (-1.5 / dy), -1.5 / dy)
            end
        elseif dy == -1 and x*x + (z+1.2)^2 < 0.278^2 and y > 0.91 then
            probe[callback](probe, 11, x, 0.91, z, y - 0.91, 0, 1, 0, 0, 11)
        end
    end
    stock, g_localPlayer, g_isDedicatedServer = 10, nil, true
    player.getLookRay = function() error("server must not depend on the remote player's camera") end
    assert(M.handleRequestServer(vehicle, "motorOil", "take", player))
    hose = completeLoad(true)
    assert(not hose[specName].showVisuals)
    player:setCurrentHandTool(hose)
    assert(not M.handleRequestServer(vehicle, "motorOil", "toggle", player, {99,1,0,0,-1,0}))
    assert(not M.handleRequestServer(vehicle, "motorOil", "toggle", player, {0,1,0,0,0,0}))
    local function deliver(event, connection)
        wire, cursor = {}, 0
        event:writeStream(0, server)
        ADS_DrainHoseEvent.emptyNew():readStream(0, connection)
        assert(cursor == #wire)
    end
    local ray = {0,1.6,0,0,-0.8,-0.6}
    deliver(ADS_DrainHoseEvent.new(vehicle, "motorOil", "toggle", ray), owner)
    assert(active)
    hose:onUpdate(300)
    ADS_FieldDrain.updateServer(1000)
    assert(drum.liters == 1 and spills == 0 and hose.dirty == 1)
    for i = 1, 100 do hose:onUpdate(50) end
    assert(hose.dirty == 1, "stationary aim is not relayed again")
    bit32 = {btest = function(a,b) return a == b end}
    wire, cursor = {}, 0
    hose:onWriteUpdateStream(0, owner, 1)
    assert(#wire == 1 and not wire[1], "the operator receives no aim echo")
    wire, cursor = {}, 0
    hose:onWriteStream(0, observer)
    remote:onReadStream(0, server)
    assert(cursor == #wire and remote[specName].observerRay[1] == 0)
    local move = ADS_DrainHoseEvent.new(vehicle, "motorOil", "aim", {1,1.6,0,0,-0.8,-0.6}, hose)
    deliver(move, observer)
    assert(hose[specName].remoteRay[1] == 0, "another player cannot redirect the hose")
    deliver(move, owner)
    hose:onUpdate(100)
    ADS_FieldDrain.updateServer(1000)
    assert(pan.liters == 1 and drum.liters == 1 and spills == 0 and hose.dirty == 2)
    wire, cursor = {}, 0
    hose:onWriteUpdateStream(0, observer, 1)
    remote:onReadUpdateStream(0, 0, server)
    assert(cursor == #wire and remote[specName].observerRay[1] == 1)
    deliver(ADS_DrainHoseEvent.new(vehicle, "motorOil", "toggle"), owner)
    hose:onUpdate(100)
    assert(not active and not hose[specName].sentRay and not hose[specName].remoteRay)
    assert(not M.setAimServer(hose, player, ray))
    assert(M.handleRequestServer(vehicle, "motorOil", "return", player))

    -- Sample the actual owner's input path at 20 Hz. Small movements must
    -- accumulate against the last sent ray. Closed hoses send nothing.
    g_isDedicatedServer, g_server, g_localPlayer = false, nil, player
    local sent, x, pouring = {}, 0, false
    local connection = {sendEvent = function(_, event) sent[#sent + 1] = event end}
    g_client = {getServerConnection = function() return connection end}
    player.getLookRay = function() return x, 1.6, 0, 0, -0.8, -0.6 end
    ADS_FieldDrain.isActive = function() return pouring end
    hose.isServer, hose.isDeleted, player.held = false, false, hose
    hose:onToggle(nil, 1)
    assert(#sent == 1 and sent[1].action == "toggle" and sent[1].ray[1] == 0)
    pouring = true
    for i = 1, 100 do hose:onUpdate(50) end
    assert(#sent == 1, "no recurring owner events at rest")
    for i = 1, 6 do x = i * 0.001; hose:onUpdate(50) end
    assert(#sent == 2 and sent[2].action == "aim" and sent[2].tool == hose)
    for i = 1, 20 do x = i * 0.01; hose:onUpdate(50) end
    assert(#sent == 12, "one second of continuous movement produces ten aim updates")
    pouring = false
    for i = 1, 20 do x = i * 0.02; hose:onUpdate(50) end
    assert(#sent == 12, "closed hoses produce no aim updates")
end

print("Drain hose lifecycle, collection, spill placement, R return and canister audio passed")

