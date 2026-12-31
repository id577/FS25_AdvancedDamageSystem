dofile("scripts/ADS_Units.lua")
-- The holder and FillUnit APIs stand in for the native vehicle and player.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
local function noop() end
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
local nativeToggles = 0
LoadTrigger = {loadTriggerCallback = function(trigger, _, actor, enter, leave)
    if trigger.nativeOverlap then trigger:nativeOverlap(actor, enter, leave) end
end, toggleLoading = function() nativeToggles = nativeToggles + 1 end}
function LoadTrigger:getIsFillableObjectAvailable()
    self.selectionCalls = self.selectionCalls + 1
    for _, data in pairs(self.fillableObjects) do
        if not data.lastWasFilled and self.eligible[data.object] and data.fillUnitIndex ~= self.fullIndex then
            self.validFillableObject = data.object
            self.validFillableFillUnitIndex = data.fillUnitIndex
            return true
        end
    end
    return false
end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
TensionBelts = {
    registerOverwrittenFunctions = noop,
    getIsPlayerInTensionBeltsRange = function(self) return self.inRange, self.nearest end
}
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")

local Skid, Oil = ADS_FieldServiceSkid, ADS_OilBarrels
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local fillTypes = {11, 12, 13, 14, 2}
local levels = {10, 20, 30, 40, 7}
FillType = {DIESEL = 2, UNKNOWN = 0}
local function allowsFillType(vehicle, index, fillType)
    return vehicle:getFillUnitSupportsFillType(index, fillType)
        and (vehicle:getFillUnitFillType(index) == fillType
            or vehicle:getFillUnitFillLevel(index) <= vehicle:getFillUnitCapacity(index) * 0.05)
end
ToolType = {UNDEFINED = 0}
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
I3DUtil = {indexToObject = function(_, mapping) return mapping end}
local position = {player = {0, 0, 0}, motor = {0, 1, 1}, filler = {0, 1, 2}, other = {1, 1, 1},
    skidLightSwitch = {0.8, 1, 1.3}, skidCraneSwitch = {-0.656, 2.45, -0.712}}
function getWorldTranslation(node) return unpack(position[node]) end
function localToWorld(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x + nx, y + ny, z + nz
end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x - nx, y - ny, z - nz
end
local access, speed, running, held = true, 0, false, nil
g_time = 1
g_server = {}
g_currentMission = {accessHandler = {canPlayerAccess = function() return access end}}
local player = {
    rootNode = "player",
    targeter = {getLastLookRay = function() return 0, 1, 0, 0, 0, 1 end},
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function() return held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(_, tool) held = tool end
}
g_localPlayer = player
local lampVisibility = {}
local rotations, translations, scales = {}, {}, {}
function setRotation(node, _, _, angle) rotations[node] = angle end
function setTranslation(node, x, y, z) translations[node] = {x, y, z} end
function setScale(node, _, length) scales[node] = length end
local lampUpdates, craneUpdates = 0, 0
function setVisibility(node, on) lampVisibility[node] = on end
local displays = {"skidDisplayMotorOil", "skidDisplayUtto", "skidDisplayHydraulic", "skidDisplayCoolant", "skidDisplayDiesel"}
local displayChildren = {}
for _, display in ipairs(displays) do
    local children = {}
    for i = 1, 3 do
        for digit = 0, 9 do children[#children + 1] = display .. ":digit" .. i .. "_" .. digit end
    end
    displayChildren[display] = children
end
function getName(node) return node:match(":(.+)$") or node end
function getNumOfChildren(node) return displayChildren[node] ~= nil and #displayChildren[node] or 0 end
function getChildAt(node, index) return displayChildren[node][index + 1] end
local function readDisplay(index)
    local text = ""
    for _, node in ipairs(displayChildren[displays[index]]) do
        if lampVisibility[node] then text = text .. node:sub(-1) end
    end
    return text
end
g_i18n = {getText = function(_, key) return key end}
local station = {
    [specKey] = {}, isServer = true, isClient = true,
    -- The skid's vehicle XML maps every skid node; the cart's and the Daily's are not on it.
    i3dMappings = setmetatable({}, {__index = function(_, id)
        return id:find("^cart") == nil and id:find("^daily") == nil and id or nil
    end}),
    supportedFuels = {[FillType.DIESEL] = true},
    getNextDirtyFlag = function(self)
        self.lastFlag = self.lastFlag == nil and 8 or self.lastFlag * 2
        return self.lastFlag
    end,
    raiseDirtyFlags = function(_, flag)
        if flag == 8 then
            lampUpdates = lampUpdates + 1
        else
            assert(flag == 16)
            craneUpdates = craneUpdates + 1
        end
    end,
    raiseActive = function() end,
    getLastSpeed = function() return speed end,
    getOwnerFarmId = function() return 1 end,
    getFillUnits = function() return levels end,
    getFillUnitExactFillRootNode = function(_, index) return index == 5 and "skidDieselFillRoot" or nil end,
    getFillUnitSupportedFillTypes = function(self, index)
        assert(index == 5)
        return self.supportedFuels
    end,
    getFillUnitSupportsFillType = function(self, index, fillType)
        if index == 5 then return self.supportedFuels[fillType] == true end
        return fillTypes[index] == fillType
    end,
    getFillUnitAllowsFillType = Utils.overwrittenFunction(allowsFillType, Skid.getFillUnitAllowsFillType),
    addDeleteListener = noop,
    removeDeleteListener = noop,
    getFillUnitFillType = function(_, index) return fillTypes[index] end,
    getFillUnitFillLevel = function(_, index) return levels[index] end,
    getFillUnitCapacity = function(_, index) return 100 * index end,
    addFillUnitFillLevel = function(_, _, index, delta, fillType)
        assert(fillTypes[index] == fillType)
        levels[index] = levels[index] + delta
        return delta
    end
}
local function holder(kind)
    local dock = {parent = station, holderType = kind, holderNode = kind == "ADSSKIDGUN_MOTOROIL" and "motor" or "other",
        activatable = {takeText = "Take %s", storeText = "Return %s"}}
    local gun = {[Oil.GUN_SPEC] = {}, typeDesc = kind, spec_tethered = {attachedHolder = dock},
        getCarryingPlayer = function(self) return self.carrier end,
        raiseActive = function() end, raiseDirtyFlags = function() end}
    function gun:setHolder(target)
        dock.stored = target == dock and self or nil
        self.carrier = target == player and target or nil
        if target == dock then held = nil end
    end
    dock.stored = gun
    function dock:getHandTool() return self.stored end
    function dock:getSpawnedHandTool() return gun end
    function dock:getCanPickupHandTool(tool) return self.stored == nil and tool == gun end
    return dock, gun
end
local motor, motorGun = holder("ADSSKIDGUN_MOTOROIL")
local utto, uttoGun = holder("ADSSKIDGUN_UTTO")
local hydraulic, hydraulicGun = holder("ADSSKIDGUN_HYDRAULIC")
local coolant, coolantGun = holder("ADSSKIDGUN_COOLANT")
local diesel, dieselGun = holder("ADSSKIDGUN_DIESEL")
local air, airGun = holder("ADSAIRGUN")
local cables, cableTool = holder("ADSCHARGERCABLES")
station.spec_handToolHolders = {handToolHolders = {diesel, air, motor, cables, utto, hydraulic, coolant}}
Skid.onLoad(station)
assert(station[specKey].fuelFillUnitIndex == 5 and station.supportedFuels[FillType.DIESEL]
    and next(station.supportedFuels, FillType.DIESEL) == nil, "without Red Diesel only regular diesel is registered")
assert(lampVisibility.skidWorkLights == false and lampVisibility.skidRearLightOff == true
    and lampVisibility.skidSideLightsOff == true, "the station loads with dark lights")
local loaded = {}
local function finish(_, dock) loaded[#loaded + 1] = dock end
Skid.onHandToolHolderFinished(station, finish, diesel, {key = "vehicle.handToolHolders.handToolHolder(1)"})
assert(#loaded == 0, "an early completion waits for the earlier XML entry")
Skid.onHandToolHolderFinished(station, finish, motor, {key = "vehicle.handToolHolders.handToolHolder(0)"})
assert(loaded[1] == motor and loaded[2] == diesel, "native stream and save use XML order")
ADS_MobileServiceWorkshop.onRegistered(station)
ADS_ServiceFluids.onRegistered(station)
for index, liters in ipairs(levels) do
    assert(readDisplay(index) == tostring(liters), "initialize each display from its own tank")
end
levels[1], levels[5] = 9.2, 400
Skid.onFillUnitFillLevelChanged(station, 1)
Skid.onFillUnitFillLevelChanged(station, 5)
assert(readDisplay(1) == "9" and readDisplay(5) == "400" and readDisplay(2) == "20",
    "level changes redraw only the affected meters in whole liters")
levels[1], levels[5] = 10, 7

ADS_Canisters = {getFluidInfo = function(fillType) return {consumableKey = fillType, tier = 1} end}
for index, tool in ipairs({motorGun, uttoGun, hydraulicGun, coolantGun, dieselGun}) do
    local fillType, liters, _, source, tank, capacity = Oil.getGunFluid(tool)
    assert(fillType == fillTypes[index] and liters == levels[index] and source == station
        and tank == index and capacity == 100 * index, "each gun uses its own tank, independent of holder load order")
end
local source, outlet, tank = Skid.getToolSupply(airGun)
assert(source == station and outlet == "skidHoseAirGun" and tank == nil)
source, outlet = Skid.getToolSupply(cableTool)
local cableHolder, leads = Skid.getChargerMount(station)
assert(source == station and outlet == "skidCablesStart" and cableHolder == cables)
assert(leads.outlets.pos == "skidCablesStart" and leads.outlets.neg == "skidCablesStartNegative")
ADS_VehicleToolBox = {MAX_SLOTS = 16}
assert(Skid.getStorageSlotCount() == 12)
assert(Skid.getMaterialLiters(station) == 100, "material allocation excludes diesel")
assert(Skid.getGunPoint(motorGun, station) == nil, "a station gun cannot refill its own supply")

-- A held canister gets the filler of its fluid with the tank's slot.
do
    local can = {getCarryingPlayer = function() return player end}
    local fluid, amount = fillTypes[2], 5
    position[station[specKey].fillers[2]] = {0, 1, 1}
    ADS_Canisters.isCanisterHandTool = function(tool) return tool == can end
    ADS_Canisters.getHeldPourFluid = function() return fluid, amount end
    ADS_Canisters.getContentInfo = function(t)
        if t == FillType.DIESEL then return {isFuel = true} end
        return ADS_Canisters.getFluidInfo(t)
    end
    local point = Skid.getGunPoint(can, station)
    assert(point ~= nil and point.station == station and point.slot == 2 and point.fillType == fluid)
    amount = 0
    assert(Skid.getGunPoint(can, station) == nil, "an empty canister")
    assert(Skid.getSlotTank(station, 0) == nil and Skid.getSlotTank(station, 6) == nil, "no waste tanks")
    fluid, amount = FillType.DIESEL, 20
    position[station[specKey].fillers[5]] = {0, 1, 1}
    point = assert(Skid.getGunPoint(can, station))
    assert(point.slot == 5 and Skid.getSlotTank(station, point.slot) == 5, "FC20 selects the service diesel filler")
    assert(Skid.getSlotTank({}, 1) == nil and Skid.getSlotTank(nil, 1) == nil)
    assert(Skid.getSlotTank(station, 2) == 2)
    local farm = player.farmId
    player.farmId = station:getOwnerFarmId()
    assert(Skid.canReachSlot(station, 2, player))
    player.farmId = 77
    assert(not Skid.canReachSlot(station, 2, player), "another farm's station")
    player.farmId = station:getOwnerFarmId()
    local z = position.player[3]
    position.player[3] = 20
    assert(not Skid.canReachSlot(station, 2, player), "out of reach")
    position.player[3], player.farmId = z, farm
    local supports, free = station.getFillUnitSupportsFillType, station.getFillUnitFreeCapacity
    station.getFillUnitFreeCapacity = function(_, index) return 100 * index - levels[index] end
    station.getFillUnitSupportsFillType = function(_, index, kind) return index == 2 and (kind == fillTypes[2] or kind == 999) end
    local room, other = Skid.getSlotRoom(station, 2, fillTypes[2])
    assert(room == 200 - levels[2] and not other)
    room, other = Skid.getSlotRoom(station, 2, 999)
    assert(room == 0 and other, "another grade")
    assert(Skid.getSlotRoom(station, 2, 5000) == 0)
    station.getFillUnitSupportsFillType, station.getFillUnitFreeCapacity = supports, free
    ADS_Canisters.isCanisterHandTool = nil
end

assert(not motor.activatable:getIsActivatable(), "stations do not use the native R action")
-- Exercise the HUD projection for both the station query and the real input
-- router below. The test camera faces +Z at the rack and +X at the crane.
dofile("gui/hud/ADS_ServicePointHud.lua")
g_cameraManager = {getActiveCamera = function() return "stationCamera" end}
g_screenAspectRatio = 16/9
function getNearClip() return 0.1 end
do
    local transform = worldToLocal
    function worldToLocal(node, x, y, z)
        if node ~= "stationCamera" then return transform(node, x, y, z) end
        local ox, oy, oz, dx, _, dz = player.targeter:getLastLookRay()
        return (x-ox)*dz - (z-oz)*dx, y-oy, -(x-ox)*dx - (z-oz)*dz
    end
    function project(x, y, z)
        local side, up, depth = worldToLocal("stationCamera", x, y, z)
        return 0.5 - side / (depth * g_screenAspectRatio), 0.5 - up / depth, 0.5
    end
end
local _, takePoint = Skid.getHolderPoints(player, station)
assert(takePoint.holder == motor and takePoint.title == "Take " .. motorGun.typeDesc)
assert(takePoint.tank == 1 and not takePoint.waste and not takePoint.diesel)
do
    local hud = ADS_ServicePointHud
    local radius = hud.getStationMarkerDiameter() * 0.5
    local function focus()
        local _, point = Skid.getHolderPoints(player, station)
        return point
    end
    for _, aspect in ipairs({5/4, 16/9, 21/9}) do
        g_screenAspectRatio = aspect
        for _, depth in ipairs({0.4, 1, 1.8}) do
            local edge = radius * depth
            position.motor = {edge * 0.99, 1, depth}
            assert(focus().holder == motor, "inside the horizontal rim")
            position.motor = {0, 1 + edge * 0.99, depth}
            assert(focus().holder == motor, "inside the vertical rim")
            position.motor = {edge * 1.02, 1, depth}
            assert(not focus(), "the enlarged focus art cannot widen the target")
            position.motor = {edge * 0.75, 1 + edge * 0.75, depth}
            assert(not focus(), "corners of the enclosing square miss the circle")
        end
    end
    g_screenAspectRatio = 16/9
    local oldNode = utto.holderNode
    utto.holderNode = "utto"
    position.motor, position.utto = {-0.03, 1, 1}, {0.03, 1, 1}
    assert(not focus(), "empty space between neighbouring holders is not actionable")
    position.motor, position.utto = {-0.008, 1, 0.5}, {0.012, 1, 1.5}
    local winner = focus()
    assert(winner.holder == utto and winner.tank == 2, "closest on screen wins even if farther from the world ray")
    local query, draw, projectPoint = hud.getSkidHolderPoints, hud.drawStationMarker, project
    local projections, draws, focused, last = 0, 0, 0, nil
    project = function(...)
        projections = projections + 1
        return projectPoint(...)
    end
    local projectedAtSelection
    hud.getSkidHolderPoints = function(p)
        local points, best = Skid.getHolderPoints(p, station)
        projectedAtSelection = projections
        return points, best
    end
    hud.drawStationMarker = function(x, y, selected, _, _, _, point)
        draws, last = draws + 1, point
        if selected then
            assert(point.holder == winner.holder and x == winner.screenX and y == winner.screenY)
            focused = focused + 1
        else
            assert(point.tank == nil, "only the selected holder resolves a tank")
        end
    end
    hud.drawSkidHolderPoints(player)
    assert(focused == 1 and last.holder == utto and draws > 1, "draw the chosen marker above its neighbours")
    assert(projections == projectedAtSelection and projections > draws, "reuse projections and skip off-screen holders")
    hud.getSkidHolderPoints, hud.drawStationMarker, project = query, draw, projectPoint
    position.utto = {0, 1, 2.3}
    assert(focus().holder == motor, "a centred distant holder cannot steal a reachable one")
    position.motor = {0, 1, -1}
    assert(not focus(), "behind the camera")
    position.motor = {0, 1, 0.05}
    assert(not focus(), "inside the near clip")
    position.motor, utto.holderNode, position.utto = {0, 1, 1}, oldNode, nil
    local camera, projection = g_cameraManager, project
    g_cameraManager = nil
    assert(not focus(), "no invisible input target without a camera")
    g_cameraManager = camera
    project = function() return 0.5, 0.5, 1.2 end
    assert(not focus(), "clipped markers have no hit area")
    project = function() error("unexpected projection") end
    local points, selected = Skid.getHolderPoints(player, station, true)
    assert(#points > 0 and not selected, "station discovery asks only for world positions")
    g_isDedicatedServer = true
    assert(not focus(), "a dedicated host does not run marker selection")
    g_isDedicatedServer, project = nil, projection
end
do
    local spec = station[specKey]
    local saved = motor.holderType
    for kind, expected in pairs({ADSSKIDGUN_UTTO = 2, ADSSKIDGUN_HYDRAULIC = 3,
        ADSSKIDGUN_COOLANT = 4, ADSSKIDGUN_DIESEL = 5, ADSSKIDWASTE_OIL = 6, ADSSKIDWASTE_COOLANT = 7}) do
        motor.holderType = kind
        local _, selected = Skid.getHolderPoints(player, station)
        assert(selected.tank == expected and (selected.waste == true) == (expected > 5)
            and (selected.diesel == true) == (expected == 5), kind)
    end
    motor.holderType = saved
    local tanks = spec.tanks
    spec.tanks = {[1] = 12}
    local _, mapped = Skid.getHolderPoints(player, station)
    assert(mapped.tank == 12 and mapped.tank == select(3, Skid.getToolSupply(motorGun)))
    spec.tanks = tanks
end
Skid.activateHolderPoint(player, takePoint)
assert(held == motorGun and motor:getHandTool() == nil)
assert(Skid.transferHolderTool(station, player, 1, true) == false, "a stale take request cannot return a tool")
assert(Skid.transferHolderTool(station, player, 2, false) == false, "the other holder rejects the gun")
local _, returnPoint = Skid.getHolderPoints(player, station)
assert(returnPoint.holder == motor and returnPoint.title == "Return " .. motorGun.typeDesc)
assert(returnPoint.tank == 1 and returnPoint.take == false)
Skid.activateHolderPoint(player, returnPoint)
assert(held == nil and motor:getHandTool() == motorGun)
speed = 1
local _, movingPoint = Skid.getHolderPoints(player, station)
assert(movingPoint == nil and not Skid.transferHolderTool(station, player, 1, true))
speed, access = 0, false
assert(not Skid.transferHolderTool(station, player, 1, true))
access = true
position.player[3] = 20
assert(not Skid.transferHolderTool(station, player, 1, true))
local distantPoints, distantFocus = Skid.getHolderPoints(player, station)
assert(#distantPoints == 8 and distantFocus == nil, "holders and switch have display positions outside action reach")
position.player[3] = 0

-- FS25 publishes its shared joint only after notifying the mounted pallet.
do
    local calls = {}
    local skid = {isServer = true, typeName = "ADS_TEST.adsFieldServiceSkid",
        [specKey] = {craneProgress = 0}, raiseActive = noop, getTensionBeltNodeId = function() return 42 end}
    local joints = {}
    local carrier = {spec_tensionBelts = {objectsToJoint = joints}}
    local old = {}
    for _, name in ipairs({"setJointTranslationLimitSpring", "setJointRotationLimitSpring",
            "setJointTranslationLimit", "setJointRotationLimit"}) do
        local key = name
        old[key] = _G[key] or false
        _G[key] = function(id, axis, a, b, c)
            assert(id == 71 and axis >= 0 and axis <= 2)
            if key:find("Spring") then assert(a == 0 and b == 0)
            else assert(a == true and b == 0 and c == 0) end
            assert(not calls[key .. axis], "only configure each axis once")
            calls[key .. axis] = true
        end
    end
    Skid.onDynamicMountTypeChanged(skid, 1, carrier)
    joints[42] = {object = skid, jointIndex = 71}
    Skid.onUpdate(skid, 16)
    Skid.onUpdate(skid, 16)
    Skid.onDynamicMountTypeChanged(skid, 0, nil)
    Skid.onDynamicMountTypeChanged(skid, 1, carrier)
    Skid.onDynamicMountTypeChanged(skid, 0, nil)
    Skid.onUpdate(skid, 16)
    skid.isServer = false
    Skid.onDynamicMountTypeChanged(skid, 1, carrier)
    Skid.onUpdate(skid, 16)
    for key, original in pairs(old) do
        for axis = 0, 2 do assert(calls[key .. axis], key) end
        _G[key] = original or nil
    end
end

-- A pickup scans four metres above the bed, including the rack and loose cargo.
do
    local oldUtil, oldLocal, oldDir, oldTranslation = SpecializationUtil, localToLocal, worldDirectionToLocal, getTranslation
    SpecializationUtil = {registerOverwrittenFunction = function(t, name, fn)
        t[name] = Utils.overwrittenFunction(t[name], fn)
    end}
    function localToLocal(node, deck) return worldToLocal(deck, getWorldTranslation(node)) end
    function worldDirectionToLocal(_, x, y, z) return x, y, z end
    function getTranslation(node) return 0, 0, node end
    position.deck = {2, 2, 3}
    position[41], position[42], position[43] = {2, 0.775, 3}, {2.3, 1.999, 3.2}, {2, 0.775, 4.3}
    local function vehicle(name)
        local v = {name = name, typeName = name, inRange = true, nearest = "native",
            spec_tensionBelts = {objectsToJoint = {}, hasTensionBelts = true}, [specKey] = {},
            supportedFuels = {[FillType.DIESEL] = true}, isClient = false,
            getIsPlayerInTensionBeltsRange = TensionBelts.getIsPlayerInTensionBeltsRange,
            tensionBeltActivationTriggerCallback = function(self, inside) self.spec_tensionBelts.isPlayerInTrigger = inside end,
            getObjectToMount = function(self, candidates)
                local found, count = {}, 0
                for id, object in pairs(candidates) do
                    found[id] = {physics = id, object = object}
                    count = count + 1
                end
                return found, count
            end}
        TensionBelts.registerOverwrittenFunctions(v)
        return setmetatable(v, {__index = station})
    end
    local pickup, skid = vehicle("pickup2017"), vehicle("ADS_TEST.adsFieldServiceSkid")
    local box, ordinary = {}, {}
    local cargo = {[41] = skid, [42] = box, [43] = ordinary}
    local roof = skid.spec_tensionBelts
    roof.linkNode, roof.sortedBelts = "deck", {{startNode = .355}, {startNode = .025}, {startNode = -.465}}
    Skid.onLoad(skid)
    local lower, n = pickup:getObjectToMount(cargo)
    assert(n == 2 and lower[41] and lower[43] and not lower[42], "carrier fastened first")
    local upper, m = skid:getObjectToMount({[42] = box, [43] = pickup})
    assert(m == 1 and upper[42] and not upper[43], "the rack cannot fasten its carrier")
    roof.objectsToJoint[42] = upper[42]
    assert(select(2, pickup:getObjectToMount({[42] = box})) == 0, "upper belt first, carrier belt misses skid")
    skid.isClient, skid.tensionMountObject = true, pickup
    skid:tensionBeltActivationTriggerCallback(true)
    for _, belt in ipairs(roof.sortedBelts) do
        player.getLookRay = function() return 3.25, 1.7, 3 + belt.startNode, -0.9, 0.44, 0 end
        assert(not pickup:getIsPlayerInTensionBeltsRange())
        assert(select(2, skid:getIsPlayerInTensionBeltsRange()) == belt)
    end
    skid.inRange = false
    assert(not pickup:getIsPlayerInTensionBeltsRange() and not skid:getIsPlayerInTensionBeltsRange(),
        "an unreachable rack must not redirect a click to a lower strap")
    skid.inRange = true
    local oldDedicated = g_isDedicatedServer
    g_isDedicatedServer = true
    player.getLookRay = function() error("headless server must not query local aim") end
    assert(pickup:getIsPlayerInTensionBeltsRange())
    assert(select(2, pickup:getObjectToMount(cargo)) == 2)
    g_isDedicatedServer = oldDedicated
    player.getLookRay = function() return 3.25, 1.7, 3, -0.8, -0.6, 0 end
    assert(pickup:getIsPlayerInTensionBeltsRange() and not skid:getIsPlayerInTensionBeltsRange())
    skid:tensionBeltActivationTriggerCallback(false)
    local oldMountable = MountableObject
    MountableObject = {MOUNT_TYPE_NONE = 0}
    skid.dynamicMountType = 1
    assert(not Skid.canLiftSkid(skid))
    skid.tensionMountObject, skid.dynamicMountType = nil, 0
    Skid.onDynamicMountTypeChanged(skid, 0, nil)
    assert(Skid.canLiftSkid(skid) and roof.objectsToJoint[42].object == box)
    skid.getAttacherVehicle = function() return "hook" end
    assert(not Skid.getSkidSupportsTensionBelts(skid, function() return true end))
    assert(select(2, pickup:getObjectToMount({[42] = box})) == 0, "box remains with the suspended skid")
    MountableObject = oldMountable
    local oldCharger, oldBox = ADS_MobileCharger, ADS_VehicleToolBox
    ADS_VehicleToolBox = nil
    ADS_MobileCharger, skid.isClient = {removeCables = noop}, false
    Skid.onDelete(skid)
    ADS_MobileCharger, ADS_VehicleToolBox = oldCharger, oldBox
    assert(select(2, pickup:getObjectToMount({[42] = box})) == 1, "deleting the skid releases its deck region")
    player.getLookRay = nil
    SpecializationUtil, localToLocal, worldDirectionToLocal, getTranslation = oldUtil, oldLocal, oldDir, oldTranslation
end

-- A stopped remote pallet needs more Vehicle:update calls to settle its smoothed speed.
do
    local wasActive, interpolating = false, true
    local previousRaiseActive, previousCharger = station.raiseActive, ADS_MobileCharger
    ADS_MobileCharger = {updateStationCables = noop}
    station.isServer, station.synchronizePosition = false, true
    station.networkTimeInterpolator = {isInterpolating = function() return interpolating end}
    station.raiseActive = function() wasActive = true end
    position.skidLockerInteractionLeft = {0.5, 0, 0}
    position.skidLockerInteractionRight = {-0.5, 0, 0}
    speed = 5
    Skid.onUpdate(station)
    assert(not wasActive, "native interpolation already keeps a moving station active")
    assert(Skid.getNearStorage(player) == nil, "the locker stays closed above the speed limit")
    assert(Skid.getStorageDisplayMarker(station, player, true) == nil)

    local limit = ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
    interpolating = false
    while speed > limit do
        wasActive = false
        Skid.onUpdate(station)
        assert(wasActive, "keep updating while the client's stopped station still looks too fast")
        speed = speed * 0.9 -- Vehicle:updateVehicleSpeed with zero movement.
    end
    wasActive = false
    Skid.onUpdate(station)
    assert(not wasActive, "the client can stop updating once the station is usable")
    g_time = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
    local _, resumedPoint = Skid.getHolderPoints(player, station)
    assert(resumedPoint ~= nil and resumedPoint.holder == motor, "tool access returns without moving the station")
    assert(Skid.getNearStorage(player) == station, "locker access returns without moving the station")

    position.skidLockerInteractionLeft, position.skidLockerInteractionRight = {-0.5, 0, 0}, {0.5, 0, 0}
    local marker, gap, previewOnly = Skid.getStorageDisplayMarker(station, player, true)
    assert(marker == "skidLockerInteractionLeft" and gap < 0 and previewOnly)
    assert(Skid.getStorageMarker(station, player) == nil, "the inner face does not offer storage access")
    position.player[1] = 0.75
    marker, gap, previewOnly = Skid.getStorageDisplayMarker(station, player, true)
    assert(marker == "skidLockerInteractionRight" and not previewOnly)
    access = false
    assert(Skid.getStorageDisplayMarker(station, player, true) == nil)
    assert(Skid.getHolderPoints(player, station, true, true) == nil)
    position.player[1], access = 0, true

    station.isServer, speed = true, 5
    Skid.onUpdate(station)
    assert(not wasActive, "the host uses native server physics updates")
    speed, station.synchronizePosition, station.networkTimeInterpolator = 0, nil, nil
    position.skidLockerInteractionLeft, position.skidLockerInteractionRight = nil, nil
    station.raiseActive, ADS_MobileCharger = previousRaiseActive, previousCharger
end

-- Exercise the registered primary action in both empty and occupied hands.
PlayerInputComponent = {update = noop, registerActionEvents = noop, registerGlobalPlayerActionEvents = noop}
InputAction = {ACTIVATE_HANDTOOL = "click"}
HandTool = {
    addActionEvent = function(self, _, target, callback)
        self.click = function(value) callback(target, "click", value) end
    end,
    registerActionEvents = noop
}
ADS_ServicePointHud = {
    selectStationMarker = ADS_ServicePointHud.selectStationMarker,
    getSkidHolderPoints = function(p) return Skid.getHolderPoints(p, station) end,
    getCaseChoice = noop,
    getFocus = noop
}
dofile("scripts/input/ADS_PlayerInput.lua")
local unrelatedClicks = 0
local function unrelatedAction() unrelatedClicks = unrelatedClicks + 1 end
local hands = {spec_hands = {}, getCarryingPlayer = function() return player end}
HandTool.addActionEvent(hands, "click", hands, unrelatedAction, true, false)
hands.click(1)
assert(held == nil, "a press only arms the holder action")
position.motor[1] = 0.03
hands.click(0)
assert(held == nil and unrelatedClicks == 0, "release just outside the icon cancels even within the former 12 cm radius")
position.motor[1] = 0
do
    local node = utto.holderNode
    utto.holderNode, position.utto = "utto", {0.01, 1, 1}
    g_time = g_time + 1
    hands.click(1)
    position.motor[1] = -0.015
    hands.click(0)
    assert(held == nil and unrelatedClicks == 0, "switching between overlapping icons cancels the original press")
    position.motor[1], utto.holderNode, position.utto = 0, node, nil
end
g_time = g_time + 1
hands.click(1)
hands.click(0)
assert(held == motorGun and unrelatedClicks == 0, "the primary click selects the holder, not vanilla pickup")
HandTool.addActionEvent(motorGun, "click", motorGun, unrelatedAction, true, true)
g_time = g_time + 1
motorGun.click(1)
motorGun.click(0)
assert(held == nil and motor:getHandTool() == motorGun and unrelatedClicks == 0,
    "clicking a return point consumes the tool's own primary action")

local switchSounds = {}
ADS_Audio = {play = function(_, id) switchSounds[#switchSounds + 1] = id end}
position.motor[1], position.skidLightSwitch[1] = 1, 0
g_time = g_time + 1
hands.click(1)
hands.click(0)
assert(lampVisibility.skidWorkLights and not lampVisibility.skidRearLightOff and not lampVisibility.skidSideLightsOff)
assert(lampUpdates == 1 and unrelatedClicks == 0, "the switch consumes primary input and dirties the light state")
assert(Skid.setWorkLightsServer(station, player, true) and lampUpdates == 1, "duplicate requests are idempotent")
access = false
assert(not Skid.setWorkLightsServer(station, player, false) and lampVisibility.skidWorkLights)
access = true

local wire = {}
function streamWriteBool(_, value) wire[#wire + 1] = value; return value end
function streamReadBool() return table.remove(wire, 1) end
function streamWriteFloat32(_, value) wire[#wire + 1] = value end
function streamReadFloat32() return table.remove(wire, 1) end
bit32 = {btest = function(mask, flag) return mask == flag end}
local peer = {[specKey] = {workLightsDirtyFlag = 8, craneDirtyFlag = 16}, isClient = true, raiseActive = noop,
    getLastSpeed = station.getLastSpeed}
Skid.onWriteStream(station, 1, nil)
Skid.onReadStream(peer, 1, nil)
assert(peer[specKey].workLightsOn == true and #wire == 0)
assert(#switchSounds == 1 and switchSounds[1] == "tool.fieldServiceSkid.switchOn",
    "the click plays once and initial synchronization stays silent")
g_time = g_time + 1
hands.click(1)
hands.click(0)
Skid.onWriteUpdateStream(station, 1, {getIsServer = function() return false end}, 8)
Skid.onReadUpdateStream(peer, 1, 0, {getIsServer = function() return true end})
assert(peer[specKey].workLightsOn == false and #wire == 0 and lampUpdates == 2)
assert(#switchSounds == 3 and switchSounds[2] == "tool.fieldServiceSkid.switchOff"
    and switchSounds[3] == "tool.fieldServiceSkid.switchOff", "switch-off plays on the host and connected peer")
ADS_Audio = nil
position.motor[1], position.skidLightSwitch[1] = 0, 0.8

-- Complete deployment is replicated as a workshop capability, separately from visual progress.
do
    local oldManager, travel = g_animationManager, {}
    peer[specKey].craneNodes = {Mast = "mast", Boom = "boom", Brace = "brace", Tip = "tip", Hook = "hook",
        Hoist = "peerHoist", feed = {"feed1", "feed2", "feed3", "feed4"}}
    g_animationManager = {setPrevShaderParameter = function(_, node, param, value, _, _, _, _, prev)
        assert(param == "handChainTravel" and prev == "prevHandChainTravel")
        travel[node] = value
    end}
    local originalTargeter, previousCharger = player.targeter, ADS_MobileCharger
    ADS_MobileCharger = {updateStationCables = noop}
    assert(Skid.getWorkshopStations()[station] and Skid.isWorkshopActive(station) and Skid.isWorkshopActive(peer),
        "stationary skids offer workshop service with the crane folded")
    assert(not Skid.isWorkshopCraneReady(station) and not Skid.isWorkshopCraneReady(peer),
        "the registered skid and late joiner start with the crane folded")
    assert(not Skid.setCraneServer(station, player, true), "cannot deploy through the compressor cabinet")

    position.player = {-1.35, 0, -0.712}
    player.targeter = {getLastLookRay = function() return -1.35, 2.45, -0.712, 1, 0, 0 end}
    do
        local previousMountable, oldType = MountableObject, station.typeName
        MountableObject = {MOUNT_TYPE_NONE = 0, MOUNT_TYPE_DYNAMIC = 1}
        station.typeName = g_currentModName .. ".adsFieldServiceSkid"
        station.adsCanLiftSkid = Skid.canLiftSkid
        local hook
        station.getAttacherVehicle = function() return hook end
        local function nativeAllowed() return true end
        station.dynamicMountType = MountableObject.MOUNT_TYPE_DYNAMIC
        local allowed, reason = Skid.isSkidLiftAllowed(station, nativeAllowed, 1, {})
        assert(not allowed and reason == "ads_skid_lift_blocked", "release the existing mount first")
        station.dynamicMountType = MountableObject.MOUNT_TYPE_NONE
        station[specKey].craneProgress = 0.1
        assert(not station:adsCanLiftSkid(), "the boom must finish folding")
        station[specKey].craneProgress = 0
        station[specKey].craneDeployed = true
        assert(not station:adsCanLiftSkid(), "deployment already requested")
        station[specKey].craneDeployed = false
        assert(Skid.isSkidLiftAllowed(station, nativeAllowed, 1, {}))
        allowed, reason = Skid.isSkidLiftAllowed(station, function() return false, "farm" end, 2, {})
        assert(not allowed and reason == "farm", "preserve native access checks")
        hook = {}
        assert(not Skid.getSkidSupportsTensionBelts(station, nativeAllowed))
        assert(not Skid.isWorkshopActive(station) and not Skid.setCraneServer(station, player, true))
        hook = nil
        assert(Skid.getSkidSupportsTensionBelts(station, nativeAllowed) and Skid.isWorkshopActive(station))
        station.typeName, MountableObject = oldType, previousMountable
        station.adsCanLiftSkid, station.dynamicMountType, station.getAttacherVehicle = nil, nil, nil
    end
    local _, point = Skid.getHolderPoints(player, station)
    assert(point.craneDeployed == false and point.title == "ads_skid_crane_deploy"
        and point.distance > ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH, "switch is aimed from below a tall pickup bed")
    held = motorGun
    assert(not Skid.setCraneServer(station, player, true), "crane controls require empty hands")
    held, access = nil, false
    assert(not Skid.setCraneServer(station, player, true), "only players with access can deploy")
    access = true
    position.player[1] = -4
    assert(not Skid.setCraneServer(station, player, true), "the server enforces the reach limit")
    position.player[1] = -1.35

    local carrierSpeed = 1
    station.getDynamicMountObject = function()
        return {getLastSpeed = function(_, followAttacher) assert(followAttacher); return carrierSpeed end}
    end
    assert(not Skid.setCraneServer(station, player, true), "a moving trailer blocks deployment even if the skid reports zero")
    assert(not Skid.isWorkshopActive(station), "a moving trailer blocks workshop service with the crane folded")
    carrierSpeed = 0
    g_time = g_time + 1
    hands.click(1)
    hands.click(0)
    assert(station[specKey].craneDeployed and craneUpdates == 1 and not Skid.isWorkshopCraneReady(station))
    assert(Skid.setCraneServer(station, player, true) and craneUpdates == 1, "duplicate deployment is idempotent")

    local half = ADS_Config.FIELD_SERVICE_SKID.CRANE_DURATION_MS / 2
    Skid.onUpdate(station, half)
    assert(next(travel) == nil, "the loop stays idle until the hoist appears")
    assert(station[specKey].craneProgress == 0.5 and not Skid.isWorkshopCraneReady(station))
    _, point = Skid.getHolderPoints(player, station)
    assert(point.motion == 0.5 and point.title == "ads_sd_crane_deploying")
    assert(rotations.skidCraneMast == math.pi * 0.5 and rotations.skidCraneBoom < 0
        and not lampVisibility.skidCraneHoist, "mast clears the tray before the boom opens")
    Skid.onWriteStream(station, 1, nil)
    Skid.onReadStream(peer, 1, nil)
    assert(peer[specKey].craneProgress == 0.5 and not Skid.isWorkshopCraneReady(peer) and #wire == 0,
        "joining during deployment receives the current pose and crane availability")
    Skid.onUpdate(peer, half)
    assert(math.abs(travel.peerHoist - 0.640) < 1e-6, "a joining client derives hand chain travel from the replicated pose")
    assert(peer[specKey].craneProgress == 1 and not Skid.isWorkshopCraneReady(peer), "client animation cannot unlock the crane")

    local clientConnection = {getIsServer = function() return false end}
    local serverConnection = {getIsServer = function() return true end}
    local function syncCrane()
        Skid.onWriteUpdateStream(station, 1, clientConnection, 16)
        Skid.onReadUpdateStream(peer, 1, 0, serverConnection)
        assert(#wire == 0, "crane update has symmetric read and write order")
    end
    -- Sample the same hook height while paying out and winding in. Only the
    -- lowest independent run has emerged at this point, above the hook run.
    local function checkChainFeed()
        assert(scales.skidCraneChains == nil and lampVisibility.skidCraneHoist)
        assert(math.abs(travel.skidCraneHoist - 0.2025) < 1e-6, "reversing returns the loop to the same phase")
        assert(math.abs(translations.skidCraneHook[2] + 0.434) < 1e-6)
        assert(translations.skidCraneFeed1[2] == 0 and translations.skidCraneFeed2[2] == 0
            and translations.skidCraneFeed3[2] == 0 and math.abs(translations.skidCraneFeed4[2] + 0.098) < 1e-6)
    end
    Skid.onUpdate(station, half * 0.875)
    checkChainFeed()
    Skid.onUpdate(station, half * 0.125)
    assert(Skid.isWorkshopCraneReady(station) and craneUpdates == 2, "server unlocks the crane at the deployment endpoint")
    _, point = Skid.getHolderPoints(player, station)
    assert(point.motion == nil and point.title == "ads_skid_crane_fold")
    assert(math.abs(rotations.skidCraneMast + rotations.skidCraneBoom + rotations.skidCraneHoist) < 1e-6
        and math.abs(translations.skidCraneTip[1] + 1.38) < 1e-6 and scales.skidCraneChains == nil
        and math.abs(translations.skidCraneHook[2] + 0.784) < 1e-6
        and lampVisibility.skidCraneHoist, "deployed hoist hangs vertically at full reach")
    local brace = rotations.skidCraneMast + rotations.skidCraneBrace
    local boom = rotations.skidCraneMast + rotations.skidCraneBoom
    local dx, dy = -0.455 * math.cos(boom), 0.34 - 0.455 * math.sin(boom)
    assert(math.abs(dx * math.sin(brace) - dy * math.cos(brace)) < 1e-6
        and math.cos(brace) > 0, "the deployed brace points at the boom pin")
    syncCrane()
    assert(Skid.isWorkshopCraneReady(peer), "the completed deployment unlocks the crane on the client")
    carrierSpeed = 1
    assert(not Skid.isWorkshopActive(station), "server checks live movement before offering workshop service")
    Skid.onUpdate(station, half * 0.125)
    checkChainFeed()
    carrierSpeed = 0
    _, point = Skid.getHolderPoints(player, station)
    assert(point.motion == 0.0625 and point.title == "ads_sd_crane_folding", "folding counts forward from the deployed position")
    carrierSpeed = 1
    Skid.onUpdate(station, half * 0.875)
    assert(station[specKey].craneProgress == 0.5 and craneUpdates == 3, "the server folds a moving crane immediately")
    syncCrane()
    assert(peer[specKey].craneProgress == 0.5 and not Skid.isWorkshopCraneReady(peer))
    Skid.onUpdate(station, half)
    syncCrane()
    assert(station[specKey].craneProgress == 0 and peer[specKey].craneProgress == 0 and craneUpdates == 4)
    carrierSpeed = 0
    Skid.onUpdate(station, half)
    assert(Skid.isWorkshopActive(station) and not Skid.isWorkshopCraneReady(station) and craneUpdates == 4,
        "stopping restores workshop service and keeps the crane folded")
    assert(rotations.skidCraneMast == 0 and rotations.skidCraneBoom == 0 and rotations.skidCraneBrace == 0
        and translations.skidCraneTip[1] == -0.89 and not lampVisibility.skidCraneHoist, "folded pose restored")
    station.getDynamicMountObject = nil
    g_animationManager = oldManager
    player.targeter, ADS_MobileCharger = originalTargeter, previousCharger
    position.player = {0, 0, 0}
end

dofile("scripts/items/ADS_HandTools.lua")
local visible = {}
function setVisibility(node, state) visible[node] = state end
cableTool.isClient = true
cableTool["spec_ADS_TEST.adsHandTools"] = {
    toolKind = "jumperCables", isMobileChargerCables = true, leftPairNode = 1, rightPairNode = 2
}
adsHandTools.onHandToolStored(cables, cableTool)
assert(visible[1] == false and visible[2] == false, "both clamps are hidden on the station")
cables.stored = nil
adsHandTools.onHandToolTaken(cables, cableTool)
assert(visible[1] and visible[2], "both clamps are shown when taken")
cables.stored = cableTool

local fuel, engineFuel = 44, FillType.DIESEL
local tractor = {
    getOwnerFarmId = function() return 1 end,
    getConsumerFillUnitIndex = function(_, fillType) return fillType == engineFuel and 2 or nil end,
    getFillUnitAllowsFillType = function(_, index, fillType) return index == 2 and fillType == engineFuel end,
    getFillUnitExactFillRootNode = function() return "filler" end,
    getFillUnitCapacity = function() return 50 end,
    getFillUnitFreeCapacity = function(_, index, fillType)
        assert(index == 2 and fillType == engineFuel)
        return 50 - fuel
    end,
    getFillUnitFillLevelPercentage = function() return fuel / 50 end,
    getLastSpeed = function() return 0 end,
    getIsMotorStarted = function() return running end,
    addFillUnitFillLevel = function(_, _, index, delta, fillType)
        assert(index == 2 and fillType == engineFuel)
        local accepted = math.min(delta, 50 - fuel)
        fuel = fuel + accepted
        return accepted
    end
}
g_currentMission.vehicleSystem = {vehicles = {tractor, station}}
local feedback
Oil.showGunFeedback = function(reason) feedback = reason end
assert(Skid.transferHolderTool(station, player, 5, true))
local dieselPoint = Skid.getDieselPoint(dieselGun, tractor)
assert(dieselPoint.vehicle == tractor and dieselPoint.aimed and not dieselPoint.exterior and dieselPoint.y == position.filler[2],
    "a reachable native filler keeps its original position")
assert(not Oil.startGunPourServer(player, dieselGun, station), "cannot fuel the supplying station")
running = true
assert(not Oil.startGunPourServer(player, dieselGun, tractor) and feedback == Oil.GUN_FEEDBACK.ENGINE_RUNNING)
running = false
do
    dofile("scripts/items/ADS_OilGunHandTool.lua")
    local Tool, spec = ADS_OilGunHandTool, dieselGun[Oil.GUN_SPEC]
    local oldInput, oldBinding, oldComponent = Input, g_inputBinding, PlayerInputComponent
    local oldTarget, oldHud = ADS_Canisters.findPourTarget, ADS_ServicePointHud
    local alt, wheel, target = false, 1, tractor
    Input = {KEY_lalt = 3, MOUSE_BUTTON_WHEEL_UP = 1, MOUSE_BUTTON_WHEEL_DOWN = -1,
        isKeyPressed = function() return alt end, isMouseButtonPressed = function(key) return wheel == key end}
    PlayerInputComponent = {INPUT_CONTEXT_NAME = "player"}
    g_inputBinding = {getContextName = function() return "player" end}
    ADS_Canisters.findPourTarget = function() return target end
    ADS_ServicePointHud = nil
    dieselGun.getIsHeld = function() return true end
    dieselGun.getIsActiveForInput = dieselGun.getIsHeld
    Oil.updateGunPourClient(dieselGun, 10)
    assert(Oil.getGunFlowHud(dieselGun) == nil, "plain wheel is free before starting")
    alt = true
    Oil.updateGunPourClient(dieselGun, 10)
    local percent, rate, locked, visible = Oil.getGunFlowHud(dieselGun)
    assert(percent == 125 and rate == 5 and not locked and visible)
    alt, wheel = false, 0
    Oil.updateGunPourClient(dieselGun, 2000)
    assert(Oil.getGunFlowHud(dieselGun) == nil, "preset panel expires")
    local oldAudio, oldClient, clicks = ADS_Audio, dieselGun.isClient, 0
    dieselGun.isClient = true
    ADS_Audio = {play = function(owner, id)
        assert(owner == dieselGun and id == "tool.oilDispenser.triggerLock")
        clicks = clicks + 1
    end}
    Tool.onLockAction(dieselGun, nil, 1)
    assert(clicks == 0, "no latch sound before starting")
    Tool.onPourAction(dieselGun, nil, 1)
    Tool.onLockAction(dieselGun, nil, 1)
    Tool.onLockAction(dieselGun, nil, 1)
    Tool.onPourAction(dieselGun, nil, 0)
    assert(clicks == 1, "one click per latch, no repeats on held input or release")
    ADS_Audio, dieselGun.isClient = oldAudio, oldClient
    assert(spec.triggerLocked and spec.isPouring and Oil.getGunFlowFactor(dieselGun) == 1.25)
    Oil.updateGunPourServer(dieselGun, 50)
    Oil.setGunFlowServer({}, dieselGun, 1)
    Oil.setGunFlowServer(player, dieselGun, 15)
    assert(Oil.getGunFlowFactor(dieselGun) == 1.25, "wrong player and out-of-range steps rejected")
    wheel = -1
    Oil.updateGunPourClient(dieselGun, 10)
    assert(Oil.getGunFlowFactor(dieselGun) == 1)
    Oil.updateGunPourServer(dieselGun, 50)
    assert(math.abs(fuel - 44.45) < 0.00001, "a split station tick uses both rates")
    for i = 1, 15 do Oil.updateGunPourClient(dieselGun, 10) end
    assert(Oil.getGunFlowFactor(dieselGun) == 0.1)
    Tool.onPourAction(dieselGun, nil, 1)
    assert(not spec.isPouring and not spec.triggerLocked, "next primary press stops")
    Tool.onPourAction(dieselGun, nil, 0)
    Tool.onPourAction(dieselGun, nil, 1)
    Tool.onLockAction(dieselGun, nil, 1)
    target = nil
    Oil.updateGunPourClient(dieselGun, 10)
    assert(not spec.pourRequested and not spec.isPouring and not spec.triggerLocked, "aim loss releases latch")
    target = tractor
    local oldServer, oldEvent, oldNetwork = g_server, ADS_OilDispenserEvent, NetworkUtil
    NetworkUtil = {getObjectId = function(tool) assert(tool == dieselGun) return 1 end}
    local sent = 0
    g_server, ADS_OilDispenserEvent = nil, {sendPourRequest = function(_, _, start)
        sent = sent + 1
        assert(start == (sent == 1))
    end}
    Tool.onPourAction(dieselGun, nil, 1)
    Tool.onLockAction(dieselGun, nil, 1)
    Oil.updateGunPourClient(dieselGun, ADS_Config.HAND_TOOLS.OIL_GUN_REQUEST_TIMEOUT_MS)
    assert(sent == 2 and not spec.pourRequested and not spec.triggerLocked, "unconfirmed latch cannot stick")
    g_server, ADS_OilDispenserEvent, NetworkUtil = oldServer, oldEvent, oldNetwork
    fuel, levels[5] = 44, 7
    dieselGun.getIsHeld, dieselGun.getIsActiveForInput = nil, nil
    ADS_Canisters.findPourTarget, ADS_ServicePointHud = oldTarget, oldHud
    Input, g_inputBinding, PlayerInputComponent = oldInput, oldBinding, oldComponent
end
assert(Oil.startGunPourServer(player, dieselGun, tractor))
assert(Oil.getLocalPourDisplay().targetIsTank, "diesel uses a plain fill bar")
Oil.updateGunPourServer(dieselGun, 1000)
assert(fuel == 48 and levels[5] == 3, "refueling transfers four liters in one second")
Oil.updateGunPourServer(dieselGun, 5000)
assert(fuel == 50 and levels[5] == 1 and levels[1] == 10, "transfer stops at the recipient capacity")
assert(not dieselGun[Oil.GUN_SPEC].isPouring and feedback == Oil.GUN_FEEDBACK.REACHED_MAX)
assert(Skid.pourDiesel(station, 5, tractor, 2, 1) == 0 and levels[5] == 1, "rejected fuel goes back to the station")

do
    for _, choice in ipairs({{}, {design9 = 2, tensionBelts = 2}}) do
        local skid = setmetatable({
            [specKey] = {}, isClient = false, typeName = g_currentModName .. ".adsFieldServiceSkid",
            configurations = choice, supportedFuels = {[FillType.DIESEL] = true}
        }, {__index = station})
        Skid.onLoad(skid)
        if choice.design9 == nil then
            assert(skid[specKey].craneSwitch ~= nil, "legacy SU-400 keeps its crane")
        else
            assert(skid[specKey].craneSwitch == nil and not Skid.setCraneServer(skid, player, true),
                "the rack alone must not enable crane controls")
        end
    end
end

-- Exercise the same load and pour paths with the optional fill type registered.
local redDiesel = 3
FillType.RED_DIESEL = redDiesel
local redSkid = setmetatable({
    [specKey] = {}, isClient = false,
    supportedFuels = {[FillType.DIESEL] = true}
}, {__index = station})
Skid.onLoad(redSkid)
assert(redSkid:getFillUnitSupportsFillType(5, redDiesel) and redSkid:getFillUnitSupportsFillType(5, FillType.DIESEL))
assert(not redSkid:getFillUnitSupportsFillType(1, redDiesel))
ADS_MobileServiceWorkshop.onRegistered(redSkid)
ADS_ServiceFluids.onRegistered(redSkid)
assert(not redSkid:getFillUnitAllowsFillType(5, redDiesel), "a diesel residue cannot be overwritten")

local carrier = {
    getRootVehicle = function(self) return self end,
    getHasObjectMounted = function(_, object) return object == redSkid end
}
function entityExists() return true end
CollisionFlag = {FILLABLE = 1, getHasGroupFlagSet = function() return true end}
g_currentMission.getNodeObject = function() return carrier end
local redTrigger = {
    fillableObjects = {},
    source = {getSupportedFillTypes = function() return {[redDiesel] = true} end},
    fillTypes = {[redDiesel] = true}
}
LoadTrigger.loadTriggerCallback(redTrigger, 1, 2, true, false)
assert(next(redTrigger.fillableObjects) == nil, "a loaded skid cannot switch at a red-only trigger")
levels[5], fillTypes[5] = 0, FillType.UNKNOWN
redTrigger.fillTypes = {[FillType.DIESEL] = true}
LoadTrigger.loadTriggerCallback(redTrigger, 1, 2, true, false)
assert(next(redTrigger.fillableObjects) == nil, "the carried skid respects trigger fuel filters")
redTrigger.fillTypes = {[redDiesel] = true}
LoadTrigger.loadTriggerCallback(redTrigger, 1, 2, true, false)
local entry = redTrigger.fillableObjects.skidDieselFillRoot
assert(entry.object == redSkid and entry.fillUnitIndex == 5, "an empty carried skid registers at a red-only trigger")
LoadTrigger.loadTriggerCallback(redTrigger, 1, 2, false, true)
assert(next(redTrigger.fillableObjects) == nil, "leaving the trigger removes the skid")

-- Fastening inside the pump precedes the carrier's mounted-object lookup.
do
    local originalLookup, originalUtil = g_currentMission.getNodeObject, SpecializationUtil
    local mount
    SpecializationUtil = {registerEventListener = function(_, event, owner)
        if event == "onDynamicMountTypeChanged" then mount = owner[event] end
    end}
    Skid.registerEventListeners({name = "ADS_TEST.adsFieldServiceSkid"})
    SpecializationUtil = originalUtil
    local pickup = {getRootVehicle = carrier.getRootVehicle, getHasObjectMounted = function() return false end}
    local inlet = "skidDieselFillRoot"
    local pump = {fillableObjects = {}, source = redTrigger.source, selectionCalls = 0, eligible = {[redSkid] = true}}
    function pump:nativeOverlap(node, enter)
        local obj = node == inlet and redSkid or pickup
        self.fillableObjects[node] = enter and {object = obj, fillUnitIndex = obj == pickup and 1 or 5} or nil
    end
    g_currentMission.getNodeObject = function() return pickup end
    local function cross(id, inside)
        LoadTrigger.loadTriggerCallback(pump, 1, id, inside, not inside, false, id == "actor" and inlet or id)
    end
    cross("truck", true)
    assert(not pump.fillableObjects[inlet])
    mount(redSkid, 1, pickup)
    local tank = assert(pump.fillableObjects[inlet])
    local nativeDriver = function() return true end
    redSkid.getDynamicMountObject = function() return pickup end
    pickup.getLastSpeed = function() return 8 end
    assert(not Skid.getAllowLoadTriggerActivation(redSkid, nativeDriver))
    pickup.getLastSpeed = function() return 0 end
    access = false
    assert(not Skid.getAllowLoadTriggerActivation(redSkid, nativeDriver))
    access = true
    assert(Skid.getAllowLoadTriggerActivation(redSkid, nativeDriver))
    redSkid.getDynamicMountObject = nil
    tank.lastWasFilled = true
    assert(LoadTrigger.getIsFillableObjectAvailable(pump) and pump.validFillableObject == redSkid)
    cross("actor", true)
    mount(redSkid, 0, nil)
    assert(pump.fillableObjects[inlet] == tank, "direct contact survives unfastening")
    mount(redSkid, 1, pickup)
    cross("actor", false)
    assert(pump.fillableObjects[inlet] == tank, "belt contact survives losing the direct contact")
    mount(redSkid, 0, nil)
    assert(not pump.fillableObjects[inlet], "unfastening removes the last contact")
    cross("truck", false)
    local daily = {[specKey] = {isDaily = true}, rootNode = "other", getLastSpeed = station.getLastSpeed}
    local oldPosition = position.player
    position.player = position.other
    assert(Skid.getAllowLoadTriggerActivation(daily, function() return false end), "Daily on foot")
    position.player = {0, 0, 15}
    assert(not Skid.getAllowLoadTriggerActivation(daily, function() return false end))
    position.player = oldPosition
    pump.eligible = {[daily] = true}
    for _, index in ipairs({1, 6}) do
        pump.fullIndex = 7 - index
        pump.fillableObjects = {last = {object = daily, fillUnitIndex = index, lastWasFilled = true},
            full = {object = daily, fillUnitIndex = pump.fullIndex}}
        assert(LoadTrigger.getIsFillableObjectAvailable(pump) and pump.validFillableFillUnitIndex == index)
    end
    g_currentMission.getNodeObject = originalLookup
end

-- WB-600 is an attached implement, never mounted cargo. A pump can see
-- the pickup, the exact filler on the compound body, or both in either order.
do
    local oldUtil, oldLookup, oldPosition = SpecializationUtil, g_currentMission.getNodeObject, position.player
    local hooks = {}
    SpecializationUtil = {
        registerOverwrittenFunction = function(_, name, fn) hooks[name] = fn end,
        registerEventListener = function(_, name, owner) hooks[name] = owner[name] end
    }
    local bodyType = {name = g_currentModName .. ".adsSuperDutyWorkshop"}
    Skid.registerOverwrittenFunctions(bodyType)
    Skid.registerEventListeners(bodyType)
    SpecializationUtil = oldUtil
    assert(hooks.getCanBePickedUp == nil and hooks.onPreDetach)
    local pickup = {getRootVehicle = carrier.getRootVehicle, getHasObjectMounted = function() return false end}
    local listeners = 0
    local bed = setmetatable({
        [specKey] = {isBed = true, fuelFillUnitIndex = 5, fuelFillRootNode = "bedInlet"},
        spec_handToolHolders = {handToolHolders = {}}, rootNode = "other", rootVehicle = pickup,
        addDeleteListener = function() listeners = listeners + 1 end,
        removeDeleteListener = function() listeners = listeners - 1 end
    }, {__index = redSkid})
    ADS_ServiceFluids.onRegistered(bed)
    g_currentMission.getNodeObject = function(_, id) return id == "body" and bed or pickup end
    local pump = {
        fillableObjects = {}, source = {getSupportedFillTypes = function() return {[FillType.DIESEL] = true} end},
        nativeOverlap = function(self, node, enter, leave)
            if node ~= "bedInlet" then return end
            if enter then
                self.fillableObjects[node] = {object = bed, fillUnitIndex = 5}
                bed:addDeleteListener(self)
            elseif leave then
                self.fillableObjects[node] = nil
                bed:removeDeleteListener(self)
            end
        end,
        setIsLoading = function(self, state) self.isLoading = state end
    }
    local function cross(id, inside)
        LoadTrigger.loadTriggerCallback(pump, 1, id, inside, not inside, false, id == "body" and "bedInlet" or id)
    end
    local function allowed() return hooks.getAllowLoadTriggerActivation(bed, function() return false end) end
    assert(hooks.getAllowLoadTriggerActivation(bed, function() return true end), "pickup driver")
    cross("pickup", true)
    local tank = pump.fillableObjects.bedInlet
    assert(tank.object == bed and tank.fillUnitIndex == 5)
    cross("body", true)
    cross("pickup", false)
    assert(pump.fillableObjects.bedInlet == tank and listeners == 1)
    cross("body", false)
    assert(listeners == 0 and next(pump.fillableObjects) == nil)
    cross("body", true)
    cross("pickup", true)
    cross("body", false)
    assert(listeners == 1 and pump.fillableObjects.bedInlet)
    pump.isLoading, pump.currentFillableObject, pump.validFillableObject = true, bed, bed
    hooks.onPreDetach(bed)
    assert(not pump.isLoading and not pump.validFillableObject and listeners == 0)
    bed.rootVehicle = bed
    cross("pickup", true)
    assert(next(pump.fillableObjects) == nil, "nearby pickup cannot register a detached bed")
    cross("body", true)
    position.player = position.other
    assert(pump.fillableObjects.bedInlet and allowed(), "detached body, player beside filler")
    -- Partial fill followed by coupling without either vehicle leaving the pump.
    local partial = pump.fillableObjects.bedInlet
    partial.lastWasFilled = true
    pump.fillableObjects.pickup = {object = pickup, fillUnitIndex = 1}
    bed.rootVehicle = pickup
    hooks.onRootVehicleChanged(bed, pickup)
    assert(allowed() and listeners == 1, "attached body still accepts the player on foot")
    pump.selectionCalls, pump.eligible = 0, {[bed] = true}
    assert(LoadTrigger.getIsFillableObjectAvailable(pump) and pump.validFillableObject == bed)
    assert(pump.selectionCalls == 2 and partial.lastWasFilled, "full pickup must not block a partial refill")
    pump.eligible[pickup] = true
    assert(LoadTrigger.getIsFillableObjectAvailable(pump) and pump.validFillableObject == pickup)
    assert(pump.selectionCalls == 3, "the native choice wins without a retry")
    pump.eligible = {}
    assert(not LoadTrigger.getIsFillableObjectAvailable(pump), "retry cannot bypass eligibility")
    cross("body", false)
    assert(pump.fillableObjects.bedInlet == partial, "pickup contact survives lowering the body")
    hooks.onPreDetach(bed)
    assert(listeners == 0 and not pump.fillableObjects.bedInlet)
    hooks.onRootVehicleChanged(bed, pickup)
    assert(pump.fillableObjects.bedInlet and listeners == 1, "reattach without a new pickup entry")
    hooks.onPreDetach(bed)
    bed.rootVehicle, pump.fillableObjects.pickup = bed, nil
    cross("body", true)
    access = false
    assert(not allowed())
    access, position.player = true, {0, 0, 15}
    assert(not allowed())
    cross("body", false)
    ADS_ServiceFluids.onDelete(bed)
    cross("body", true)
    assert(listeners == 0 and next(pump.fillableObjects) == nil, "deleted inlet no longer redirects hits")
    g_currentMission.getNodeObject, position.player = oldLookup, oldPosition
end

diesel.parent = redSkid
fuel, levels[5], fillTypes[5] = 40, 7, redDiesel
assert(not Oil.startGunPourServer(player, dieselGun, tractor) and feedback == Oil.GUN_FEEDBACK.NOT_APPLICABLE,
    "red diesel is rejected by a regular diesel engine")
engineFuel = redDiesel
g_time = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
local redPoint = Skid.getDieselPoint(dieselGun, tractor)
assert(redPoint.vehicle == tractor and redPoint.fillType == redDiesel, "red-only tractors expose a refueling point")
assert(Oil.startGunPourServer(player, dieselGun, tractor))
Oil.updateGunPourServer(dieselGun, 1000)
assert(fuel == 44 and levels[5] == 3, "red diesel uses the regular nozzle and pour rate")
levels[5], fillTypes[5] = 1, FillType.DIESEL
Oil.updateGunPourServer(dieselGun, 1000)
assert(not dieselGun[Oil.GUN_SPEC].isPouring and feedback == Oil.GUN_FEEDBACK.NOT_APPLICABLE
    and fuel == 44 and levels[5] == 1, "the server checks the fuel type throughout the pour")
assert(not Oil.startGunPourServer(player, dieselGun, tractor) and feedback == Oil.GUN_FEEDBACK.NOT_APPLICABLE,
    "regular diesel is rejected by a red diesel engine")

-- Axial-Flow 7160 has a high fuel node even though it is less than 1.5 m inside the side.
do
    local originalPlayer, originalTargeter = position.player, player.targeter
    local originalVehicles = g_currentMission.vehicleSystem.vehicles
    local geometry = ADS_Config.SERVICE_POINTS.EXTERIOR_ACCESS
    local edge, fillerZ = 4.05 * 0.5, -0.483166
    position.combine = {0, 0, 0}
    position.combineFiller = {0.72339, 3.405755, fillerZ}
    position.player = {edge + 1.49, 0, fillerZ}
    local combine = setmetatable({
        rootNode = "combine", size = {width = 4.05, length = 10.4, lengthOffset = -0.9},
        getFillUnitExactFillRootNode = function() return "combineFiller" end
    }, {__index = tractor})
    g_currentMission.vehicleSystem.vehicles = {combine, redSkid}
    player.targeter = {getLastLookRay = function() return position.player[1], geometry.MAX_HEIGHT, fillerZ, -1, 0, 0 end}
    fillTypes[5] = redDiesel
    g_time = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
    local point = Skid.getDieselPoint(dieselGun, combine)
    assert(point ~= nil and point.vehicle == combine and point.exterior and point.aimed,
        "a high filler has an aimed refueling point reachable from the ground")
    assert(point.x == position.combineFiller[1] and point.y == geometry.MAX_HEIGHT)
    ADS_ServicePoints.resetGeometryCache(combine)
    assert(Skid.getDieselFillInfo(combine, player, redDiesel) == 2, "outside reach validates the original fuel unit")
    position.player[1] = edge + 1.51
    point = Skid.getDieselPoint(dieselGun, combine)
    assert(point ~= nil and not point.aimed, "the fuel marker remains available for display past the outside reach")
    assert(Skid.getDieselFillInfo(combine, player, redDiesel) == nil, "the server uses the same outside reach")
    position.player[1] = -edge - 0.5
    assert(not Skid.getDieselPoint(dieselGun, combine).aimed,
        "the opposite side does not get focus at the fuel marker")
    position.player[1], fuel = edge + 1.49, 50
    assert(Skid.getDieselPoint(dieselGun, combine) ~= nil, "a full tank still has a refueling marker")
    local _, fullReason = Skid.getDieselFillInfo(combine, player, redDiesel)
    assert(fullReason == Oil.GUN_FEEDBACK.ALREADY_MAX)

    local oldHud, oldLookup, oldTransform = ADS_ServicePointHud, g_currentMission.getNodeObject, worldToLocal
    local oldHeld = held
    ADS_ServicePointHud = nil
    dofile("gui/hud/ADS_ServicePointHud.lua")
    local hud = ADS_ServicePointHud
    held = dieselGun
    local direct, screenX = combine.rootNode, 0.5
    position.camera = {edge + 1.5, 1.6, fillerZ}
    g_cameraManager = {getActiveCamera = function() return "camera" end}
    g_screenAspectRatio = 16/9
    getNearClip = function() return 0.1 end
    project = function() return screenX, 0.5, 0.5 end
    worldToLocal = function(node, x, y, z)
        if node == "camera" then return x, y, -1 end
        return oldTransform(node, x, y, z)
    end
    RaycastUtil = {raycastClosest = function() return direct end}
    CollisionFlag.STATIC_OBJECT, CollisionFlag.BUILDING, CollisionFlag.TERRAIN = 2, 4, 8
    CollisionFlag.TREE, CollisionFlag.VEHICLE = 16, 32
    -- Hitting the machine itself at the embedded filler must not hide the target.
    raycastAll = function(_, _, _, _, _, _, _, callback, probe)
        probe[callback](probe, combine.rootNode)
    end
    player.getLookRay = function() return player.targeter:getLastLookRay() end
    g_currentMission.getNodeObject = function(_, node) if node == combine.rootNode then return combine end end
    assert(hud.getPourTarget(dieselGun) == combine, "the selected fuel point can be used from its reachable side")
    local fc20 = {getCarryingPlayer = function() return player end}
    local previousFluid = ADS_Canisters.getHeldPourFluid
    held = fc20
    ADS_Canisters.isCanisterHandTool = function(tool) return tool == fc20 end
    ADS_Canisters.getHeldContentKey = function() return "diesel" end
    ADS_Canisters.getHeldPourFluid = function() return FillType.DIESEL, 20 end
    assert(Skid.getDieselPoint(fc20, combine) == nil, "the FC20 cannot supply red diesel")
    engineFuel = FillType.DIESEL
    local marker = assert(hud.getSkidGunPoint(fc20, true))
    assert(marker.vehicle == combine and marker.x == point.x and marker.y == point.y and marker.z == point.z,
        "the FC20 uses the same accessible filler as the service nozzle")
    local selected, slot = hud.getPourTarget(fc20)
    assert(selected == combine and slot == nil, "the server resolves the engine tank")
    ADS_Canisters.getHeldPourFluid = function() return FillType.DIESEL, 0 end
    assert(hud.getSkidGunPoint(fc20, false) == nil, "empty FC20")
    ADS_Canisters.getHeldPourFluid = function() return 11, 5 end
    assert(hud.getSkidGunPoint(fc20, false) == nil, "reused canister of oil")

    -- The optional rack belongs to the same compound actor as the SU-400.
    -- Its raycast hit still lets a canister select the filler underneath it.
    local oldParent, oldRoot = getParent, station.rootNode
    local oldPlayerPosition, oldTargeter = position.player, player.targeter
    local oldRaycast, oldNodeLookup = raycastAll, g_currentMission.getNodeObject
    station.rootNode, direct = "stationRoot", "roofRackCollision"
    position.player = {0, 0, 0}
    player.targeter = originalTargeter
    g_currentMission.getNodeObject = function(_, node)
        if node == station.rootNode then return station end
    end
    getParent = function(node) return node == "roofRackCollision" and station.rootNode or 0 end
    raycastAll = function(_, _, _, _, _, _, _, callback, probe)
        probe[callback](probe, station.rootNode)
    end
    ADS_Canisters.getHeldContentKey = function() return "uttoOil" end
    ADS_Canisters.getHeldPourFluid = function() return fillTypes[2], 5 end
    g_time = g_time + ADS_Config.SERVICE_POINTS.LOOK_INTERVAL_MS
    selected, slot = hud.getPourTarget(fc20)
    assert(selected == station and slot == 2, "the rack still allows aiming at the SU-400 tank")

    getParent, station.rootNode = oldParent, oldRoot
    position.player, player.targeter = oldPlayerPosition, oldTargeter
    direct = combine.rootNode
    raycastAll, g_currentMission.getNodeObject = oldRaycast, oldNodeLookup
    ADS_Canisters.isCanisterHandTool, ADS_Canisters.getHeldContentKey = nil, nil
    ADS_Canisters.getHeldPourFluid = previousFluid
    held, engineFuel = dieselGun, redDiesel
    assert(hud.getPourTarget(dieselGun) == combine, "switching back reacquires the nozzle target")
    raycastAll = noop
    direct, screenX = nil, 0.8
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    assert(hud.getSkidGunPoint(dieselGun, false).vehicle == combine,
        "an on-screen fuel point stays visible after the reticle leaves its machine")
    position.player[1], screenX = edge + 1.51, 0.5
    assert(hud.getSkidGunPoint(dieselGun, false) ~= nil and hud.getPourTarget(dieselGun) == nil,
        "the visible filler cannot start a pour from outside reach")
    position.player[1] = edge + ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE + 1
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    assert(hud.getSkidGunPoint(dieselGun, false) == nil, "leaving the selected machine hides the filler")
    held = oldHeld
    ADS_ServicePointHud, g_currentMission.getNodeObject, worldToLocal = oldHud, oldLookup, oldTransform

    position.player, player.targeter = originalPlayer, originalTargeter
    g_currentMission.vehicleSystem.vehicles = originalVehicles
    fuel, fillTypes[5] = 44, FillType.DIESEL
end
diesel.parent = station
assert(Skid.transferHolderTool(station, player, 5, false))
assert(Skid.transferHolderTool(station, player, 1, true))
tractor.spec_AdvancedDamageSystem = {}
ADS_Canisters.FEEDBACK = {}
ADS_Canisters.getPourPointBlockReason = function() return nil end
ADS_Canisters.getPourAccessBlockReason = function() return nil end
ADS_Canisters.isPourTargetEngineRunning = function() return false end
ADS_Consumables = {getConsumableState = function() return {} end,
    getFluidServiceKey = function(_, key) return key end,
    getFluidRoomLiters = function() return 10, 20, 0.5 end}
local used = 0
ADS_Canisters.pourIntoVehicle = function(_, supply, index, fillType, target, amount, materialLiters)
    assert(supply == station and index == 1 and fillType == 11 and target == tractor)
    assert(materialLiters == levels[1] + levels[2] + levels[3] + levels[4])
    used = used + amount
    supply:addFillUnitFillLevel(1, index, -amount, fillType)
    return amount, amount
end
assert(not Oil.startGunPourServer(player, motorGun, station), "oil cannot be poured back into its source")
assert(Oil.startGunPourServer(player, motorGun, tractor))
assert(not Oil.getLocalPourDisplay().targetIsTank, "vehicle maintenance keeps its fluid marks")
motorGun[Oil.GUN_SPEC].pourHudTargetIsTank = true
assert(Oil.getLocalPourDisplay().targetIsTank, "the local barrel-gun request also identifies a station tank")
motorGun[Oil.GUN_SPEC].pourHudTargetIsTank = nil
Oil.updateGunPourServer(motorGun, 55)
assert(used == 0, "the station waits for the timed pour step")
Oil.updateGunPourServer(motorGun, 65)
assert(used > 0 and levels[1] == 10 - used and levels[5] == 1)
assert(motorGun[Oil.GUN_SPEC].pourStepMs == 20, "the time remainder is retained")
-- The root tractor has no belts, but the native mount query finds its cargo on the trailer.
station.rootNode = "station"
position.station, position.barrel = {0, 0, 0}, {0, 0, 2}
station.getFillUnitFreeCapacity = function(_, index) return 100 - levels[index] end
local onTrailer = true
local carrier = {
    getLastSpeed = function() return 0 end,
    getHasObjectMounted = function(_, object) return onTrailer and object == station end
}
-- A player on foot beside the skid fills it at a fuel station with the native dialog.
station.size = {width = 1.5, length = 2.1, height = 1.19}
local drivenVehicle, shown = nil, nil
player.getCurrentVehicle = function() return drivenVehicle end
player.getIsInVehicle = function() return drivenVehicle ~= nil end
g_currentMission.getFarmId = function() return 1 end
SiloDialog = {show = function(callback, target, title, fillLevels) shown = {callback, target, title, fillLevels} end}
local function canStartFuel() return Skid.getAllowLoadTriggerActivation(station, function() return false end) end
local footTrigger = {validFillableObject = station, validFillableFillUnitIndex = 5, onFillTypeSelection = noop,
    source = {getName = function() return "Pump" end, getAllFillLevels = function() return {[2] = 500, [99] = 5} end}}
position.player = {0, 0, 3}
assert(canStartFuel(), "on foot beside the skid")
position.player = {0, 0, 3.5}
assert(not canStartFuel(), "on foot out of reach")
position.player = {0, 0, 3}
speed = 5
assert(not canStartFuel(), "a moving skid is not filled")
speed, access = 0, false
assert(not canStartFuel(), "no access to the skid")
access = true
LoadTrigger.toggleLoading(footTrigger)
assert(nativeToggles == 0 and shown[1] == noop and shown[2] == footTrigger and shown[3] == "Pump"
    and shown[4][2] == 500 and shown[4][99] == nil, "only fuel the skid takes is offered")
footTrigger.isLoading = true
LoadTrigger.toggleLoading(footTrigger)
assert(nativeToggles == 1, "stopping stays native")
footTrigger.isLoading = false
drivenVehicle, carrier.rootNode, position.carrier = carrier, "carrier", {0, 0, 12}
assert(canStartFuel(), "the driver keeps the 12 m reach")
LoadTrigger.toggleLoading(footTrigger)
assert(nativeToggles == 2, "the driver keeps the native dialog")
position.carrier = {0, 0, 12.1}
assert(not canStartFuel())
position.player = {0, 0, 0}
player.getIsInVehicle = function() return false end
player.getCurrentVehicle = function() return carrier end
player.isOwner = true
MathUtil.vector2Length = function(x, y) return math.sqrt(x * x + y * y) end
-- One press takes the UTTO of both drums and leaves the other fluid alone.
local drumTypes, drumLiters = {99, 12, 12}, {150, 25, 15}
local function barrelVolume() return drumLiters[2] + drumLiters[3] end
local pallet = {
    [Oil.PALLET_SPEC] = {drums = {{present = true}, {present = true}, {present = true}}}, rootNode = "barrel",
    getOwnerFarmId = function() return 1 end,
    getFillUnitFillType = function(_, index) return drumTypes[index] end,
    getFillUnitFillLevel = function(_, index) return drumLiters[index] end,
    addFillUnitFillLevel = function(_, _, index, amount, fillType)
        assert(index >= 2 and fillType == 12)
        drumLiters[index] = drumLiters[index] + amount
        return amount
    end
}
Oil.pallets[pallet] = true
local materialTransferred = 0
ADS_ServiceMaterial = {transferCost = function(source, target, amount, available, drumIndex)
    assert(source == pallet and target == station and available == amount and drumLiters[drumIndex] == 0)
    materialTransferred = materialTransferred + amount
end}
Vehicle = {INPUT_CONTEXT_NAME = "vehicle"}
InputAction.ADS_SKID_REFILL_FROM_BARREL = "skidRefill"
GS_PRIO_HIGH = 2
g_gui = {getIsGuiVisible = function() return false end}
g_fillTypeManager = {getFillTypeTitleByIndex = function() return "UTTO" end}
g_i18n.formatVolume = function(_, liters) return tostring(liters) end
local active, click
g_inputBinding = {
    getContextName = function() return "vehicle" end,
    registerActionEvent = function(_, action, target, callback, _, _, _, startActive)
        assert(action == "skidRefill")
        active = startActive
        click = function() callback(target) end
        return true, 1
    end,
    setActionEventActive = function(_, _, value) active = value end,
    setActionEventTextVisibility = noop, setActionEventTextPriority = noop, setActionEventText = noop
}
PlayerInputComponent.registerGlobalPlayerActionEvents({player = player}, "vehicle")
Skid.updateDriverAction()
assert(active and click ~= nil, "the cab prompt is registered even when the station is on a trailer")
onTrailer = false
click()
assert(barrelVolume() == 40 and levels[2] == 20, "detach between prompt and click is rejected")
onTrailer = true
click()
assert(barrelVolume() == 0 and drumLiters[1] == 150 and levels[2] == 60 and materialTransferred == 40)
Skid.updateDriverAction()
assert(not active, "the empty barrel no longer offers the cab action")

-- Old slot IDs remain readable. Overflow objects must come back into the world.
dofile("scripts/items/ADS_VehicleToolBox.lua")
local items = {
    {uniqueId = "kept", stored = true},
    {uniqueId = "overflow", stored = true}
}
g_currentMission.vehicleSystem.vehicles = items
ADS_Canisters.CANISTER_CAPACITY_LITERS = 5
ADS_Canisters.getCanisterFluid = function() return 11, 5, 5 end
ADS_Canisters.isStored = function(item) return item.stored end
ADS_Canisters.unparkStoredServer = function(item)
    item.stored = false
    return true
end
ADS_Utils = {getDropPositionBesideVehicle = function() return 0, 0, 0 end}
function getWorldRotation() return 0, 0, 0 end
NetworkUtil = {getObjectId = function(item) return item == items[1] and 1 or 2 end}
local savedSlots = {["skid.toolBox.item(0)#slot"] = 12, ["skid.toolBox.item(0)#uniqueId"] = "kept",
    ["skid.toolBox.item(1)#slot"] = 13, ["skid.toolBox.item(1)#uniqueId"] = "overflow"}
local xml = {
    hasProperty = function(_, key) return savedSlots[key .. "#slot"] ~= nil end,
    getValue = function(_, key) return savedSlots[key] end
}
ADS_VehicleToolBox.loadState(station, xml, "skid")
ADS_VehicleToolBox.update(16)
local count, ids = ADS_VehicleToolBox.getNetworkState(station)
assert(count == 12 and ids[12] == 1 and items[1].stored and not items[2].stored)

-- Restore map hotspot, Vehicles overview visibility, and reset support over Pallet.
do
    local prevSpecializationUtil = SpecializationUtil
    local prevVehicle = Vehicle
    local prevMobileCharger = ADS_MobileCharger
    local registered = {}
    SpecializationUtil = {
        registerOverwrittenFunction = function(_, name, fn)
            registered[name] = fn
        end
    }
    ADS_MobileCharger = {getCanBePickedUp = noop}
    Skid.registerOverwrittenFunctions({})
    assert(registered.getIsMapHotspotVisible == Skid.getIsMapHotspotVisible)
    assert(registered.getShowInVehiclesOverview == Skid.getShowInVehiclesOverview)
    assert(registered.getCanBeReset == Skid.getCanBeReset)

    local palletFalse = function() return false end
    local dummyStation = {showInVehicleOverview = true, canBeReset = true}
    Vehicle = {
        getIsMapHotspotVisible = function(self) return self == dummyStation end,
        getShowInVehiclesOverview = function(self) return self.showInVehicleOverview and self.owned == true end,
        getCanBeReset = function(self) return self.canBeReset and not self.tourRunning end
    }
    assert(Skid.getIsMapHotspotVisible(dummyStation, palletFalse) == true)
    assert(Skid.getIsMapHotspotVisible({}, palletFalse) == false)

    dummyStation.owned = true
    assert(Skid.getShowInVehiclesOverview(dummyStation, palletFalse) == true)
    dummyStation.owned = false
    assert(Skid.getShowInVehiclesOverview(dummyStation, palletFalse) == false)

    dummyStation.tourRunning = false
    assert(Skid.getCanBeReset(dummyStation, palletFalse) == true)
    dummyStation.canBeReset = false
    assert(Skid.getCanBeReset(dummyStation, palletFalse) == false)

    Vehicle = nil
    dummyStation.showInVehicleOverview = true
    dummyStation.canBeReset = true
    assert(Skid.getIsMapHotspotVisible(dummyStation, palletFalse) == true)
    assert(Skid.getShowInVehiclesOverview(dummyStation, palletFalse) == true)
    assert(Skid.getCanBeReset(dummyStation, palletFalse) == true)
    dummyStation.showInVehicleOverview = false
    dummyStation.canBeReset = false
    assert(Skid.getShowInVehiclesOverview(dummyStation, palletFalse) == false)
    assert(Skid.getCanBeReset(dummyStation, palletFalse) == false)

    SpecializationUtil = prevSpecializationUtil
    Vehicle = prevVehicle
    ADS_MobileCharger = prevMobileCharger

    local skidXmlFile = assert(io.open("objects/fieldServiceSkid/fieldServiceSkid.xml", "r"))
    local skidXmlContent = skidXmlFile:read("*a")
    skidXmlFile:close()
    assert(skidXmlContent:find('<mapHotspot%s+type="TOOL"%s*/>') ~= nil,
        "fieldServiceSkid.xml must declare a TOOL mapHotspot")
end

print("Field service station holder, fuel and locker checks passed")
