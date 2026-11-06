-- Storage disposes a visual box from inside its holder's loading callback.
-- Keep normal registration and other mods' completion hooks intact, while
-- preventing the disposed holder from being registered a second time.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_ToolBoxStorageTest.lua
g_currentModName, g_currentModDirectory = "ADS_TEST", ""

local nodes, holders, activatables = {}, {}, {}
local callbackCalls, stockCalls, nextNode = 0, 0, 0
g_currentMission = {
    handToolSystem = {
        addHandToolHolder = function(_, holder)
            assert(nodes[holder.holderNode], "registered holder must have a live node")
            holders[holder] = true
        end
    },
    activatableObjectsSystem = {
        addActivatable = function(_, activatable)
            assert(nodes[activatable.handToolHolder.holderNode], "registered interaction must have a live node")
            activatables[activatable] = true
        end
    }
}

-- GIANTS completion calls back before registering. The callback may finish
-- the vehicle's loading task and synchronously dispose of the whole box.
HandToolHolder = {
    onFinishedLoading = function(holder, ...)
        stockCalls = stockCalls + 1
        holder.callback(holder.callbackTarget, holder, holder.callbackArgs)
        g_currentMission.handToolSystem:addHandToolHolder(holder)
        if holder.activationTrigger == nil then
            g_currentMission.activatableObjectsSystem:addActivatable(holder.activatable)
        end
        return "stock", nil, ...
    end,
    onSpawnedHandToolLoaded = function() end
}
HandToolHolderActivatable = { run = function() end }
local stockFinishedLoading = HandToolHolder.onFinishedLoading

Utils = {
    prependedFunction = function(original, before)
        return function(...) before(...); return original(...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end,
    overwrittenFunction = function(original, replacement)
        return function(self, ...) return replacement(self, original, ...) end
    end
}
VehicleConfigurationDataMaterial = {onLoadFinished = function() end}
dofile("scripts/items/ADS_HandTools.lua")
adsHandTools.installToolBoxColorHooks()

local function newHolder(filename, triggered, onLoad)
    nextNode = nextNode + 1
    local vehicle = {configFileName = filename, isDeleted = false}
    local holder = setmetatable({
        parent = vehicle,
        holderNode = nextNode,
        activationTrigger = triggered and nextNode + 100 or nil,
        callbackTarget = vehicle,
        callbackArgs = {}
    }, {__index = HandToolHolder})
    holder.activatable = {handToolHolder = holder}
    nodes[holder.holderNode] = true
    holder.callback = function(target, loadedHolder, args)
        assert(target == vehicle and loadedHolder == holder and args == holder.callbackArgs,
            "preserve the callback target, holder and arguments")
        callbackCalls = callbackCalls + 1
        if onLoad ~= nil then onLoad(holder, vehicle) end
    end
    return holder
end

local function dispose(holder, vehicle)
    holders[holder] = nil
    activatables[holder.activatable] = nil
    holder.activationTrigger = nil
    holder.parent = nil
    nodes[holder.holderNode] = nil
    vehicle.isDeleted = true
end

local boxFilename = "objects/toolBox/toolBox.xml"
local normal = newHolder(boxFilename, true)
normal:onFinishedLoading()
assert(callbackCalls == 1 and holders[normal], "normal box completes and registers once")
assert(not activatables[normal.activatable], "triggered holder waits for the player trigger")
dispose(normal, normal.parent)
assert(not holders[normal] and not activatables[normal.activatable], "normal deletion stays clean")

local triggerless = newHolder(boxFilename, false)
triggerless:onFinishedLoading()
assert(holders[triggerless] and activatables[triggerless.activatable], "preserve triggerless interactions")

local stored = newHolder(boxFilename, true, dispose)
stored:onFinishedLoading()
assert(stored.parent == nil and not nodes[stored.holderNode], "storage callback disposed the box")
assert(not holders[stored] and not activatables[stored.activatable], "never re-register a disposed box")
assert(callbackCalls == 3, "storage callback runs exactly once")

local deletedParent = newHolder(boxFilename, true, function(_, vehicle) vehicle.isDeleted = true end)
deletedParent:onFinishedLoading()
assert(not holders[deletedParent], "a deleted parent must not register its holder")

local normalized = newHolder("OBJECTS\\TOOLBOX\\TOOLBOX.XML", true, dispose)
normalized:onFinishedLoading()
assert(not holders[normalized], "match game filenames regardless of separators and case")
assert(stockCalls == 0, "box completion uses the guarded lifecycle")

local foreign = newHolder("otherMod/objects/toolBox/toolBox.xml", true)
local function pack(...) return {n = select("#", ...), ...} end
local result = pack(foreign:onFinishedLoading("tail", nil))
assert(stockCalls == 1 and holders[foreign], "other mods keep the original completion hook")
assert(result.n == 4 and result[1] == "stock" and result[2] == nil and result[3] == "tail" and result[4] == nil,
    "preserve original arguments and return values for other holders")

local broken = newHolder(boxFilename, true, function() error("original callback failure") end)
local ok, message = pcall(function() broken:onFinishedLoading() end)
assert(not ok and message:find("original callback failure", 1, true), "do not hide callback failures")
assert(not holders[broken], "a failed callback must not register its holder")

-- Demonstrate that the same disposal sequence fails without the guard.
local unguarded = newHolder(boxFilename, true, dispose)
ok, message = pcall(function() stockFinishedLoading(unguarded) end)
assert(not ok and message:find("registered holder must have a live node", 1, true),
    "regression fixture must reproduce the original invalid registration")
print("PASS: tool box storage disposal, normal registration, foreign hooks and callback failures")
