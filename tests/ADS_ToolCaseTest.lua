-- Case interaction: open before the native take, close on return, and cancel
-- delayed takes when the player leaves or the holder becomes unavailable.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
local config = ADS_Config.HAND_TOOLS.TOOL_CASE
local specKey = "spec_ADS_TEST.adsToolCase"
local poses, writes, nativeCalls = {}, 0, 0
I3DUtil = { indexToObject = function(_, key, mappings) return mappings[key] end }
getRotation = function() return 0, 0, 0 end
setRotation = function(node, x) poses[node], writes = x, writes + 1 end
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
VehicleConfigurationDataMaterial = { onLoadFinished = function() end }
HandToolHolder = {
    onSpawnedHandToolLoaded = function() end,
    onFinishedLoading = function() end,
    setPlayerInRange = function(holder, value) holder.isPlayerInRange = value end,
    onPickupHandTool = function(holder, tool) holder.handTool = tool; return true end,
    onDropHandTool = function(holder)
        local tool = holder.handTool
        holder.handTool = nil
        return tool
    end,
    getHandTool = function(holder) return holder.handTool end,
    getSpawnsHandTool = function() return true end,
    getSpawnedHandTool = function(holder) return holder.spawnedHandTool end
}
local player = {
    getHeldHandTool = function(self) return self.tool end,
    getIsInVehicle = function(self) return self.inVehicle == true end
}
g_localPlayer = player
HandToolHolderActivatable = {
    getIsActivatable = function(self)
        return self.allowed ~= false
    end,
    run = function(self)
        nativeCalls = nativeCalls + 1
        local holder = self.handToolHolder
        if holder.handTool ~= nil then
            player.tool = holder:onDropHandTool()
        else
            holder:onPickupHandTool(player.tool)
            player.tool = nil
        end
        return "native"
    end
}
dofile("scripts/items/ADS_ToolCase.lua")
dofile("scripts/items/ADS_HandTools.lua")
adsHandTools.installToolBoxColorHooks()
local function newCase()
    local box = {
        isClient = true, components = {}, i3dMappings = { lidPivot = 1, latchPivotL = 2, latchPivotR = 3 },
        [specKey] = {}, raiseActive = function(self) self.wakes = (self.wakes or 0) + 1 end
    }
    local tool = {}
    local holder = setmetatable({ parent = box, handTool = tool, spawnedHandTool = tool,
        activationTrigger = 10, isPlayerInRange = true }, { __index = HandToolHolder })
    holder.activatable = setmetatable({ handToolHolder = holder }, { __index = HandToolHolderActivatable })
    box.spec_handToolHolders = { handToolHolders = { holder } }
    ADS_ToolCase.onLoad(box)
    return box, holder, tool
end
local function update(box, dt) ADS_ToolCase.onUpdate(box, dt) end
local box, holder, tool = newCase()
update(box, 5000)
assert(box[specKey].progress == 0 and writes == 0, "approaching never opens the case")
holder.activatable:run()
holder.activatable:run()
update(box, config.OPEN_MS - 1)
assert(player.tool == nil and holder.handTool == tool and nativeCalls == 0, "tool stays stored until opening finishes")
assert(poses[1] < 0 and poses[2] > 0 and poses[3] > 0, "lid and both latches animate")
update(box, 1)
assert(player.tool == tool and holder.handTool == nil and nativeCalls == 1, "one take completes after 1500 ms")
assert(config.OPEN_MS == 1500, "configured interaction lasts 1.5 seconds")
holder:setPlayerInRange(false)
local settledWrites = writes
update(box, 5000)
assert(box[specKey].progress == 1 and writes == settledWrites, "case stays open while the tool is out")
holder:setPlayerInRange(true)
assert(holder.activatable:run() == "native", "return still uses the native action immediately")
update(box, config.CLOSE_MS)
assert(box[specKey].progress == 0 and poses[1] == 0 and player.tool == nil, "return closes the case even with the player nearby")

holder.activatable:run()
update(box, config.OPEN_MS / 2)
holder:setPlayerInRange(false)
update(box, config.CLOSE_MS)
assert(holder.handTool == tool and player.tool == nil and box[specKey].pendingTake == nil, "leaving cancels the delayed take")
assert(box[specKey].progress == 0, "cancelled take closes the lid")
holder:setPlayerInRange(true)
holder.activatable:run()
holder.activatable.allowed = false
update(box, 5000)
assert(holder.handTool == tool and box[specKey].pendingTake == nil, "native eligibility is rechecked")
holder.activatable.allowed = true
holder.activatable:run()
g_localPlayer = nil
update(box, 5000)
assert(holder.handTool == tool and box[specKey].pendingTake == nil, "lost player cancels safely")
g_localPlayer = player
holder.activatable:run()
player.inVehicle = true
update(box, 5000)
assert(holder.handTool == tool and box[specKey].pendingTake == nil, "entering a vehicle cancels the take")
player.inVehicle = false
holder.activatable:run()
box.isDeleted = true
update(box, 5000)
assert(holder.handTool == tool and box[specKey].pendingTake == nil, "deleted cases cannot transfer a tool")
box.isDeleted = false

-- A remote/native transfer wakes the client animation without a local request.
holder:onDropHandTool(tool)
update(box, config.OPEN_MS)
assert(box[specKey].progress == 1, "remote takes open the lid")
holder:onPickupHandTool(tool)
-- Taking again before the first closing frame must still complete once.
holder.activatable:run()
update(box, 0)
assert(player.tool == tool and box[specKey].pendingTake == nil, "already open case transfers without getting stuck")
holder.activatable:run()
update(box, config.CLOSE_MS)

-- Equal elapsed time gives the same pose for different frame sizes.
holder.activatable:run()
update(box, 450)
local largeFramePose = poses[1]
holder:setPlayerInRange(false)
update(box, 5000)
holder:setPlayerInRange(true)
holder.activatable:run()
for _ = 1, 9 do update(box, 50) end
assert(math.abs(poses[1] - largeFramePose) < 1e-9, "animation is independent of frame count")
update(box, 5000)
assert(player.tool == tool, "large time steps finish the take")
holder.activatable:run()
update(box, config.CLOSE_MS)

local foreign = setmetatable({ handToolHolder = setmetatable({ parent = {}, handTool = {} },
    { __index = HandToolHolder }) }, { __index = HandToolHolderActivatable })
assert(foreign:run() == "native" and player.tool ~= nil, "other holders keep their native action and result")
print("ADS_ToolCaseTest: PASS")
