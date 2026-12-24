-- ==========================================================
--                  THIRD-PARTY MOD COMPATIBILITY
-- ==========================================================
-- Registry for integrations with other mods. Each integration lives in its
-- own file in this folder (ADS_Compat_<ModName>.lua) and registers itself:
--
--   ADS_Compat.register({
--       modName = "FS25_SomeMod",     -- key in g_modIsLoaded
--       install = function(env) ... return true end
--   })
--
-- Mods load in alphabetical order, so most of them are not sourced yet when
-- ADS loads. ADS_Compat.tryInstallAll() is called from loadMap and on every
-- update until each integration reports success; a module whose mod is not
-- active is skipped once and never looked at again. install() receives the
-- other mod's script environment and returns true when it is done, false to
-- be retried on the next update.

ADS_Compat = ADS_Compat or {}

local C = ADS_Compat

C.modules = C.modules or {}
C.pendingCount = C.pendingCount or 0

local function log(message)
    print("[ADS_COMPAT] " .. tostring(message))
end

C.log = log

function C.isModLoaded(modName)
    return g_modIsLoaded ~= nil and g_modIsLoaded[modName] == true
end

-- Script environment of another mod: every mod runs in its own environment,
-- exposed globally under the mod name.
function C.getModEnvironment(modName)
    local ok, env = pcall(function()
        return getfenv(0)[modName]
    end)
    if ok and type(env) == "table" then
        return env
    end
    if type(_G) == "table" and type(_G[modName]) == "table" then
        return _G[modName]
    end
    return nil
end

function C.register(module)
    assert(type(module) == "table" and type(module.modName) == "string" and type(module.install) == "function",
        "ADS_Compat.register: module needs modName and install()")

    module.state = "pending"
    table.insert(C.modules, module)
    C.pendingCount = C.pendingCount + 1
end

local function tryInstall(module)
    if not C.isModLoaded(module.modName) then
        return "skipped"
    end

    local env = C.getModEnvironment(module.modName)
    if env == nil then
        return "pending"
    end

    local ok, result = pcall(module.install, env)
    if not ok then
        log(string.format("%s integration failed: %s", module.modName, tostring(result)))
        return "failed"
    end

    return result == true and "installed" or "pending"
end

function C.tryInstallAll()
    if C.pendingCount <= 0 then
        return
    end

    for _, module in ipairs(C.modules) do
        if module.state == "pending" then
            local state = tryInstall(module)
            if state ~= "pending" then
                module.state = state
                C.pendingCount = C.pendingCount - 1
                if state == "installed" then
                    log(module.modName .. " integration installed")
                end
            end
        end
    end
end

-- Runs fn and swallows errors, so a broken integration never breaks the
-- other mod's own code it is hooked into. Each module reports only once.
function C.safeCall(module, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not module.errorReported then
        module.errorReported = true
        log(string.format("%s integration error: %s", module.modName, tostring(err)))
    end
end

-- MX Pack uses zero scale to hide unused coupler variants. Their local hoses
-- still go through the native load and interpolation callbacks. A singular
-- transform produces non-finite spline coordinates and aborts vehicle loading.
local function isFiniteCoordinate(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function updateMxLocalConnectionHose(vehicle, superFunc, hose, ...)
    if vehicle.customEnvironment == "FS25_MX_Pack" and hose.connectedObject == vehicle then
        local x, y, z = localToLocal(hose.targetNode, hose.hoseNode, 0, 0, 0)
        if not (isFiniteCoordinate(x) and isFiniteCoordinate(y) and isFiniteCoordinate(z)) then
            if not vehicle.adsReportedInvalidMxLocalHose then
                vehicle.adsReportedInvalidMxLocalHose = true
                log(string.format("Skipped a local hose with invalid geometry on %s",
                    vehicle.configFileName or vehicle.customEnvironment))
            end
            return
        end
    end
    return superFunc(vehicle, hose, ...)
end

-- The native specialization copies this function to the vehicle type during
-- registration, before post-load compatibility integrations are installed.
if ConnectionHoses ~= nil and ConnectionHoses.updateConnectionHose ~= nil
    and not ConnectionHoses.adsMxLocalHoseGuardInstalled then
    ConnectionHoses.updateConnectionHose = Utils.overwrittenFunction(
        ConnectionHoses.updateConnectionHose, updateMxLocalConnectionHose)
    ConnectionHoses.adsMxLocalHoseGuardInstalled = true
end

-- When both ends of a hose coincide or line up vertically, both sag angles are
-- zero and the native regulation divides zero by zero. The resulting NaN aborts
-- the whole game update. Keeping the unregulated center point leaves the hose
-- hanging straight. Runs only for hoses that need regulation.
local function regulateCenterPointAngle(vehicle, superFunc, node, cX, cY, cZ, eX, eY, eZ, angle1, angle2, ...)
    if angle1 + angle2 <= 0 then
        return cX, cY, cZ
    end
    return superFunc(vehicle, node, cX, cY, cZ, eX, eY, eZ, angle1, angle2, ...)
end

if ConnectionHoses ~= nil and ConnectionHoses.getCenterPointAngleRegulation ~= nil
    and not ConnectionHoses.adsCenterPointGuardInstalled then
    ConnectionHoses.getCenterPointAngleRegulation = Utils.overwrittenFunction(
        ConnectionHoses.getCenterPointAngleRegulation, regulateCenterPointAngle)
    ConnectionHoses.adsCenterPointGuardInstalled = true
end
