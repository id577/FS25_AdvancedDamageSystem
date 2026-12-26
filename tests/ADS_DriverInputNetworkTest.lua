-- Input belongs to the occupant of this cab. Simulate a delayed press and
-- release across driver changes on both a dedicated server and a listen host.
local function noop() end
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(t) return {__index = t} end
InitEventClass, source, g_currentModDirectory = noop, noop, ""
ADS_Consumables = {registerMaintenanceState = noop}
ADS_VehicleState = {raiseDirty = noop}
g_currentMission = {userManager = {getUserIdByConnection = function(_, c) return c.id end}}
InputAction = {TOGGLE_MOTOR_STATE = "toggle"}
local nativeStarts, flushes = 0, 0
Motorized = {actionEventToggleMotorState = function() nativeStarts = nativeStarts + 1 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/input/ADS_ThrottleControl.lua")
dofile("scripts/events/ADS_StartButtonEvent.lua")
dofile("scripts/events/ADS_FullThrottleEvent.lua")
dofile("scripts/events/ADS_AcceleratorPedalLimitEvent.lua")
local A, P, T = AdvancedDamageSystem, ADS_VehiclePerformance, ADS_ThrottleControl
A.flushInactiveSimulation = function() flushes = flushes + 1 end
local start, full, limit = ADS_StartButtonEvent, ADS_FullThrottleEvent, ADS_AcceleratorPedalLimitEvent
local function peer(id) return {id = id, getIsServer = function() return false end} end
local first, second = peer(11), peer(22)
local server = {getIsServer = function() return true end}
local requests, broadcasts = {}, {}
function server:sendEvent(event) requests[#requests + 1] = event end
g_client = {getServerConnection = function() return server end}
g_server = {broadcastEvent = function(_, event, _, exclude, vehicle)
    assert(event.vehicle == vehicle)
    broadcasts[#broadcasts + 1] = {event = event, exclude = exclude}
end}

local function machine()
    local cab = {controllerUserId = 11, isControlled = true, isEntered = false}
    local spec = {acceleratorPedalLimit = 1, adsVehicleCapabilities = {isElectricVehicle = false},
        startButtonHeld = false, fullThrottleOverridePressed = false}
    local v = {isServer = true, isClient = true, synchronized = true, spec_enterable = cab,
        spec_AdvancedDamageSystem = spec, spec_motorized = {}, spec_drivable = {},
        clearActionEventsTable = noop, getIsADSExcluded = function() return false end,
        getIsControlled = function() return cab.isControlled end,
        getIsSynchronized = function(self) return self.synchronized end,
        -- Attached cabs and passengers can report input without owning the seat.
        getOwnerConnection = function() return first end,
        getIsEnteredForInput = function() return true end, getIsActiveForInput = function() return true end}
    return v, spec, cab
end

local function input(v, sender, pressed, value)
    start.new(v, pressed, pressed, not pressed):run(sender)
    full.new(v, pressed):run(sender)
    limit.new(v, value):run(sender)
end
local function localInput(v, pressed, value)
    P.onStartButtonAction(v, InputAction.TOGGLE_MOTOR_STATE, pressed and 1 or 0)
    A.onFullThrottleAction(v, nil, pressed and 1 or 0)
    T.onAdjustmentAction(v, nil, pressed and 1 or 0)
    T.setAcceleratorPedalLimit(v, value)
end

for _, dedicated in ipairs({true, false}) do
    g_isDedicatedServer = dedicated
    g_localPlayer = {userId = 33}
    local v, spec, cab = machine()
    local count, before = #broadcasts, flushes
    input(v, first, true, 0.8)
    assert(spec.startButtonHeld and spec.fullThrottleOverridePressed and spec.acceleratorPedalLimit == 0.8)
    assert(flushes == before + 1 and #broadcasts == count + 1 and broadcasts[#broadcasts].exclude == first)
    spec.starterAttemptInProgress = true
    localInput(v, false, 0.1)
    A.onRegisterActionEvents(v, false, false)
    assert(spec.startButtonHeld and spec.fullThrottleOverridePressed and spec.starterAttemptInProgress)
    assert(spec.acceleratorPedalLimit == 0.8 and #broadcasts == count + 1)

    -- Enterable clears the seat before raising leave, including on player deletion.
    cab.controllerUserId, cab.isControlled = 0, false
    A.onLeaveVehicle(v, false)
    assert(not spec.startButtonHeld and not spec.startButtonDown and not spec.startButtonUp)
    assert(not spec.fullThrottleOverridePressed and not spec.starterAttemptInProgress)
    assert(spec.acceleratorPedalLimit == 0.8 and #requests == 0)
    input(v, first, true, 0.1)
    assert(not spec.startButtonHeld and not spec.fullThrottleOverridePressed)
    cab.controllerUserId, cab.isControlled = second.id, true
    A.onEnterVehicle(v, false)
    input(v, first, true, 0.1)
    input(v, peer(nil), true, 0.1)
    v.synchronized = false
    input(v, second, true, 0.1)
    v.synchronized = true
    assert(not spec.startButtonHeld and not spec.fullThrottleOverridePressed and spec.acceleratorPedalLimit == 0.8)
    assert(flushes == before + 1 and #broadcasts == count + 1)
    input(v, second, true, 0.6)
    spec.starterAttemptInProgress = true
    input(v, first, false, 0.1)
    assert(spec.startButtonHeld and not spec.startButtonUp and spec.fullThrottleOverridePressed)
    assert(spec.starterAttemptInProgress and spec.acceleratorPedalLimit == 0.6)
    assert(#broadcasts == count + 2 and broadcasts[#broadcasts].exclude == second)
    start.new(v, false, false, true):run(second)
    full.new(v, false):run(second)
    assert(spec.startButtonUp and not spec.startButtonHeld and not spec.starterAttemptInProgress)
    assert(not spec.fullThrottleOverridePressed)
end

-- A host must pass the same seat check before mutating its shared server object.
local v, spec, cab = machine()
local count = #broadcasts
cab.isEntered = true
localInput(v, true, 0.1) -- local id still belongs to another cab
g_localPlayer.userId = first.id
g_isDedicatedServer = true
localInput(v, true, 0.1)
assert(nativeStarts == 0 and not spec.startButtonHeld and not spec.fullThrottleOverridePressed)
assert(not spec.throttleAdjustmentPressed and spec.acceleratorPedalLimit == 1 and #broadcasts == count)
g_isDedicatedServer = false
localInput(v, true, 0.75)
assert(nativeStarts == 1 and spec.startButtonHeld and spec.fullThrottleOverridePressed)
assert(spec.throttleAdjustmentPressed and spec.acceleratorPedalLimit == 0.75)
assert(#requests == 0 and #broadcasts == count + 1 and broadcasts[#broadcasts].exclude == nil)
input(v, second, false, 0.2)
assert(spec.startButtonHeld and spec.fullThrottleOverridePressed and spec.acceleratorPedalLimit == 0.75)
cab.isEntered, cab.isControlled, cab.controllerUserId = false, false, 0
A.onLeaveVehicle(v, true)
assert(not spec.startButtonHeld and not spec.fullThrottleOverridePressed and not spec.throttleAdjustmentPressed)
assert(spec.acceleratorPedalLimit == 0.75 and #requests == 0)

-- A spectator still receives the authoritative limit. A new remote driver
-- sends each input once and does not echo the server's synchronization.
local replica, received, seat = machine()
replica.isServer, g_server = false, nil
limit.new(replica, 0.75):run(server)
assert(received.acceleratorPedalLimit == 0.75 and #requests == 0)
seat.isEntered = true
localInput(replica, true, 0.5)
assert(#requests == 3 and requests[1].isHeld and requests[2].isPressed and requests[3].value == 0.5)
seat.isEntered, seat.isControlled, seat.controllerUserId = false, false, 0
A.onLeaveVehicle(replica, true)
assert(#requests == 3 and received.acceleratorPedalLimit == 0.5)
