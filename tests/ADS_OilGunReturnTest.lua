-- Auto-return of unequipped tethered oil guns (dispenser, drain cart, skid)
-- and drop protection, including dedicated server and MP client equip grace.
-- Run: python tests/run_tests.py ADS_OilGunReturnTest.lua
g_currentModName = "ADS"
g_currentModDirectory = "mod/"
dofile("scripts/ADS_Config.lua")

I3DUtil = { indexToObject = function(_, key, mappings) return mappings and mappings[key] end }
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
LoadTrigger = { loadTriggerCallback = function() end }
FillType = { DIESEL = 2, UNKNOWN = 0 }
ToolType = { UNDEFINED = 0 }
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end }
local visible = {}
function setVisibility(node, value) visible[node] = value end
function getName(node) return tostring(node) end
function getNumOfChildren() return 0 end
function getChildAt() return nil end
function getWorldTranslation(node)
    if type(node) == "table" and node.x ~= nil then return node.x, node.y or 0, node.z or 0 end
    return 0, 0, 0
end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x - nx, y - ny, z - nz
end
function entityExists(node) return node ~= nil end
function getParent() return 0 end

g_time = 0
g_i18n = { getText = function(_, key) return key end }
local localPlayer = {
    rootNode = { x = 0, y = 0, z = 0 },
    isDeleted = false,
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function(self) return self.held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(self, tool) self.held = tool end
}
g_localPlayer = localPlayer
local remotePlayer = {
    rootNode = { x = 0, y = 0, z = 0 },
    isDeleted = false,
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function(self) return self.held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(self, tool) self.held = tool end
}
g_currentMission = { accessHandler = { canPlayerAccess = function() return true end } }

adsHandTools = {
    setTetheredToolHolder = function(tool, superFunc, holder, noEventSend)
        return superFunc(tool, holder, noEventSend)
    end
}
ADS_Cables = { deleteCable = function() end }
ADS_OilBarrels = {
    DISPENSER_SPEC = "spec_ADS.adsOilDispenser",
    GUN_SPEC = "spec_ADS.adsOilGunHandTool",
    getGunTrolley = function() return nil end,
    getGunFluid = function() return nil, 0 end,
    showMeter = function() end,
    wakeDispenserDisplay = function() end,
    updateGunPourClient = function() end,
    updateGunPourServer = function() end,
    stopGunPourServer = function() end,
    requestGunPourStop = function() end,
    getGunPourHint = function() end
}
ADS_PushCart = { getGunCarrier = function(tool) return tool.drainCart end }

dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")

local M = ADS_OilGunHandTool
local SPEC = "spec_ADS.adsOilGunHandTool"
local UNHELD_MS = ADS_Config.HAND_TOOLS.OIL_GUN_RETURN_UNHELD_MS

local function newGunFixture(isServer, isClient, isWastePickup, drainCart)
    local holder = {
        parent = drainCart or {},
        holderNode = { x = 0, y = 0, z = 0 },
        getHandTool = function(h) return h.docked end,
        getCanPickupHandTool = function(h, t) return h.docked == nil and h.spawned == t end,
        getSpawnedHandTool = function(h) return h.spawned end
    }
    local tool = {
        isServer = isServer,
        isClient = isClient,
        isDeleted = false,
        drainCart = drainCart,
        components = {},
        i3dMappings = isWastePickup and { wasteWand = 1 } or {},
        activeCount = 0,
        held = false,
        carryingPlayer = nil,
        spec_tethered = { attachedHolder = holder, maximumRange = 8 },
        getNextDirtyFlag = function() return 1 end,
        getCarryingPlayer = function(t) return t.carryingPlayer end,
        getIsHeld = function(t) return t.held end,
        raiseActive = function(t) t.activeCount = t.activeCount + 1 end
    }
    local function baseSetHolder(t, target)
        if target == holder then
            if t.carryingPlayer ~= nil and t.carryingPlayer.held == t then
                t.carryingPlayer.held = nil
            end
            t.carryingPlayer = nil
            t.held = false
            holder.docked = t
        else
            holder.docked = nil
            t.carryingPlayer = target
        end
    end
    tool.setHolder = function(t, target, noEventSend)
        return M.setHolder(t, baseSetHolder, target, noEventSend)
    end
    holder.spawned = tool
    holder.docked = tool
    M.onLoad(tool)
    return tool, holder
end

-- 1. Oil dispenser gun: unequipping (switching to another hand tool) returns it after OIL_GUN_RETURN_UNHELD_MS.
local dispenserGun, dispenserHolder = newGunFixture(true, true, false, nil)
dispenserGun:setHolder(localPlayer)
dispenserGun.held = true
M.onHeldStart(dispenserGun)
assert(dispenserHolder:getHandTool() == nil)

-- Player switches to another tool: onHeldEnd fires while gun stays in pocket.
dispenserGun.held = false
dispenserGun.activeCount = 0
M.onHeldEnd(dispenserGun)
assert(dispenserGun.activeCount > 0, "onHeldEnd wakes the gun to count unheld time")

dispenserGun.activeCount = 0
M.onUpdate(dispenserGun, UNHELD_MS - 10)
assert(dispenserHolder:getHandTool() == nil, "gun stays carried before timeout expires")
assert(dispenserGun.activeCount > 0, "gun keeps waking while waiting to return")

dispenserGun.activeCount = 0
M.onUpdate(dispenserGun, 10)
assert(dispenserHolder:getHandTool() == dispenserGun, "gun returns to holder when OIL_GUN_RETURN_UNHELD_MS elapses")
assert(dispenserGun:getCarryingPlayer() == nil, "carrier is cleared on return")

local activeBeforeIdle = dispenserGun.activeCount
M.onUpdate(dispenserGun, 100)
assert(dispenserGun.activeCount == activeBeforeIdle, "docked gun does not spin raiseActive")

-- 2. Re-equipping before timeout cancels the pending return.
dispenserGun:setHolder(localPlayer)
dispenserGun.held = true
M.onHeldStart(dispenserGun)
dispenserGun.held = false
M.onHeldEnd(dispenserGun)
M.onUpdate(dispenserGun, UNHELD_MS - 20)
dispenserGun.held = true
M.onHeldStart(dispenserGun)
M.onUpdate(dispenserGun, 100)
assert(dispenserHolder:getHandTool() == nil and dispenserGun[SPEC].tetheredReturnMs == 0,
    "re-equipping clears the unheld timer and prevents auto-return")

-- 3. Dedicated server (isServer = true, isClient = false) on oil drain cart:
--    onHeldEnd wakes server update even without a client, and auto-returns the gun.
local drainCart = { ["spec_ADS.adsOilDrainCart"] = { phase = 0 }, isAddedToPhysics = true,
    getLastSpeed = function() return 0 end }
local cartGun, cartHolder = newGunFixture(true, false, false, drainCart)
cartGun:setHolder(remotePlayer)
cartGun.held = true
M.onHeldStart(cartGun)
cartGun.held = false
cartGun.activeCount = 0
M.onHeldEnd(cartGun)
assert(cartGun.activeCount > 0, "dedicated server wakes on onHeldEnd despite isClient == false")
M.onUpdate(cartGun, UNHELD_MS)
assert(cartHolder:getHandTool() == cartGun, "dedicated server returns unheld drain cart gun to holder")

-- 4. Remote MP client equip grace via ADS_OilDrainCart.requestGunServer and ADS_OilGunHandTool.deferUnheldReturn.
local mpCart = {
    isServer = true, isClient = false, isAddedToPhysics = true,
    rootNode = { x = 0, y = 0, z = 0 },
    ["spec_ADS.adsOilDrainCart"] = { phase = 0 },
    getIsControlled = function() return false end,
    getLastSpeed = function() return 0 end
}
local mpGun, mpHolder = newGunFixture(true, false, false, mpCart)
mpCart.spec_handToolHolders = { handToolHolders = { mpHolder } }
g_server = {}
local equipSentTo = nil
ADS_OilDrainCartGunEvent = { sendEquip = function(conn, gun) equipSentTo = { conn, gun } end }
g_currentMission.playerSystem = { getPlayerCount = function() return 0 end }
local fakeConn = {}
ADS_OilDrainCart.requestGunServer(mpCart, remotePlayer, false, fakeConn)
assert(equipSentTo ~= nil and equipSentTo[1] == fakeConn and equipSentTo[2] == mpGun,
    "server asks remote client to equip the taken gun")
assert(mpHolder:getHandTool() == nil and mpGun:getCarryingPlayer() == remotePlayer)

-- Grace window keeps the gun carried while the equip packet is in flight.
M.onUpdate(mpGun, ADS_Config.OIL_DRAIN_CART.GUN_EQUIP_TIMEOUT_MS + UNHELD_MS - 10)
assert(mpHolder:getHandTool() == nil, "remote client equip grace holds off auto-return")
-- If the client never equips, it eventually returns after grace + OIL_GUN_RETURN_UNHELD_MS.
M.onUpdate(mpGun, 10)
assert(mpHolder:getHandTool() == mpGun, "unequipped gun returns once grace + unheld delay expire")

-- If the client equips within the grace window, timer resets and gun stays carried.
ADS_OilDrainCart.requestGunServer(mpCart, remotePlayer, false, fakeConn)
M.onUpdate(mpGun, 500)
mpGun.held = true
M.onHeldStart(mpGun)
M.onUpdate(mpGun, ADS_Config.OIL_DRAIN_CART.GUN_EQUIP_TIMEOUT_MS + UNHELD_MS)
assert(mpHolder:getHandTool() == nil, "equipping within grace cancels auto-return")

-- 5. Field service skid remote grace and stowedHose visibility on setHolder.
local skidSpec = "spec_ADS.adsFieldServiceSkid"
local skidGun, skidHolder = newGunFixture(true, true, true, nil)
local skid = {
    [skidSpec] = {
        lockers = {},
        toolHolders = { skidHolder },
        toolOutlets = { 101 },
        stowedHoses = { 202 }
    },
    isServer = true, isClient = true,
    getLastSpeed = function() return 0 end
}
skidHolder.parent = skid
skidHolder.holderType = "ADSSKIDGUN_MOTOROIL"
ADS_FieldServiceSkid.transferHolderTool(skid, remotePlayer, 1, true)
assert(skidGun[SPEC].tetheredReturnMs == -ADS_Config.FIELD_SERVICE_SKID.HOLDER_EQUIP_TIMEOUT_MS,
    "field service skid defers unheld return for remote clients")
assert(visible[202] == false, "stowed hose hides when skid gun leaves holder")
skidGun:setHolder(skidHolder)
assert(visible[202] == true, "stowed hose shows again when gun returns to holder")

-- 6. Connected client never runs server auto-return; client setHolder docking wakes the gun.
local clientGun, clientHolder = newGunFixture(false, true, false, nil)
clientGun:setHolder(localPlayer)
clientGun.held = false
M.onHeldEnd(clientGun)
M.onUpdate(clientGun, UNHELD_MS + 1000)
assert(clientHolder:getHandTool() == nil, "connected client does not locally trigger server holder transfer")
clientGun.activeCount = 0
clientGun:setHolder(clientHolder, true)
assert(clientGun.activeCount > 0, "client wakes on holder dock to rebuild docked hose")

-- 7. Drop protection.
assert(M.getCanBeDropped(dispenserGun, function() return true end) == false, "tethered oil gun cannot be dropped")

print("ADS_OilGunReturnTest: PASS")
