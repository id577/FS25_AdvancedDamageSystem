-- Client/server flow of the held part and item actions (ADS_Canisters):
-- timed install with the activity panel, replacement handing the removed
-- part over, cancellation rules and destroying the held item.
-- Run from the mod root: texlua tests/ADS_PartHandActionsTest.lua

g_currentModName = "ADS"; g_currentModDirectory = "/"
local shown, sent, synced = {}, {}, {}
g_i18n = { getText = function(_, k) return k end }
g_server = {}
g_currentMission = { showBlinkingWarning = function(_, t) shown[#shown+1] = t end }
AdvancedDamageSystem = { STATUS = { MAINTENANCE = "MAINT" } }
ADS_Config = { HAND_TOOLS = { PART_INSTALL_DURATION_MS = 6000 } }
local log = {}
ADS_Maintenance = { PROCEDURE_TYPES = { REPLACE_CONSUMABLE = "RC" },
  recordManualService = function(v, procedure, targetId, quality, price)
    log[#log+1] = { isVisible = true, isManualService = true, price = price }
  end }
ADS_ConsumableActionEvent = { refreshDialogs = function() end }
local hud = nil
ADS_Hud = { setHandActivity = function(t, p, i) hud = { t, p, i } end, clearHandActivity = function() hud = nil end }
local installedSlot, blockReason, installCalls = true, nil, 0
ADS_Consumables = { PART_BLOCK_REASONS = { NOT_APPLICABLE = 1, ENGINE_RUNNING = 3 },
  getPartBlockTextKey = function(r) return "block_" .. r end,
  isConsumableInstalled = function() return installedSlot end,
  extractPartState = function() return { grade = "S", quality = "LIZARD", health = 0.2, soc = 0.1 } end,
  getPartInstallBlockReason = function() return blockReason end,
  installPart = function(v, k, s, p) installCalls = installCalls + 1; return true end }
local spawned
ADS_ConsumablePack = { getPartState = function() return { targetId = "battery", grade = "S", quality = "PREMIUM", health = 1, soc = 0.9 } end,
  spawnPartIntoHandsServer = function(p, v, k, s, c) spawned = { p, v, k, s } end }
ADS_CanisterEvent = { sendFeedback = function(c, f) sent[#sent+1] = f end, broadcastParkState = function() end }
local dialogCallback
YesNoDialog = { show = function(cb, target, text, title) dialogCallback = function(yes) cb(target, yes) end end }
dofile("scripts/items/ADS_Canisters.lua")
local M = ADS_Canisters
M.isCanisterHandTool = function(h) return h ~= nil and h[M.HAND_TOOL_SPEC_NAME] ~= nil end
M.stopPourServer = function() end
M.requestPourStop = function() end

local player = { rootNode = 5 }
g_localPlayer = player
local vehicle = { spec_AdvancedDamageSystem = { maintenanceLog = log }, getDistanceToNode = function() return 1 end }
local function newProxy()
  local detail = { delete = function(self) self.isDeleted = true end, getName = function() return "Battery" end }
  return { [M.HAND_TOOL_SPEC_NAME] = { canPour = false, vehicle = detail },
    getCarryingPlayer = function() return player end, getIsHeld = function() return true end,
    raiseActive = function() end, delete = function(self) self.isDeleted = true end }, detail
end
local target = vehicle
M.findInstallTarget = function() return target end

-- occupied slot: no confirmation, 6 s of progress, then the install
local proxy = newProxy()
M.requestInstall(proxy)
assert(dialogCallback == nil and M.isInstallInProgress(proxy), "a replacement starts without a confirmation")
for i = 1, 29 do M.updateInstallClient(proxy, 200) end
M.updateInstallClient(proxy, 200)
assert(installCalls == 1 and hud == nil and not M.isInstallInProgress(), "install after 6 s")
assert(spawned ~= nil and spawned[4].quality == "LIZARD" and spawned[4].health == 0.2, "replaced part goes to the hands")

-- empty slot: no dialog; looking away cancels
installedSlot = false; spawned = nil; dialogCallback = nil
local proxy2 = newProxy()
M.requestInstall(proxy2)
assert(dialogCallback == nil and M.isInstallInProgress(proxy2))
M.updateInstallClient(proxy2, 1000)
target = nil
M.updateInstallClient(proxy2, 200)
assert(not M.isInstallInProgress() and shown[#shown] == "ads_part_install_cancelled" and hud == nil)
target = vehicle
-- rule change (engine started) cancels with the reason
M.requestInstall(proxy2)
blockReason = 3
M.updateInstallClient(proxy2, 250)
assert(not M.isInstallInProgress() and shown[#shown] == "block_3")
blockReason = nil
-- pressing the action again cancels
M.requestInstall(proxy2); M.requestInstall(proxy2)
assert(not M.isInstallInProgress())
-- empty slot install: no spawn
M.requestInstall(proxy2); M.updateInstallClient(proxy2, 6000)
assert(installCalls == 2 and spawned == nil)

-- destroy: confirmation, then item and proxy gone
local proxy3, item = newProxy()
M.requestDestroy(proxy3)
assert(not item.isDeleted)
dialogCallback(false); assert(not item.isDeleted, "declined destroy keeps the item")
M.requestDestroy(proxy3); dialogCallback(true)
assert(item.isDeleted and proxy3[M.HAND_TOOL_SPEC_NAME].isReleased, "destroyed")
assert(M.destroyServer(player, proxy3) == false, "second destroy ignored")
-- bottom hint line: install or replace while the install can start, nothing otherwise
local proxy4 = newProxy()
installedSlot, blockReason = true, nil
assert(M.getInstallHint(proxy4, vehicle) == "ads_hint_replace_battery", "occupied slot: replace hint")
installedSlot = false
assert(M.getInstallHint(proxy4, vehicle) == "ads_hint_install_battery", "empty slot: install hint")
local _, hintIcon = M.getInstallHint(proxy4, vehicle)
assert(hintIcon == "images/icons/workshop/workshop_performance_battery_capacity.dds", "battery hint icon")
blockReason = 3
assert(M.getInstallHint(proxy4, vehicle) == nil, "blocked install: no hint")
blockReason = nil
assert(M.getInstallHint(proxy4, nil) == nil, "no target: no hint")

print("ADS_PartHandActionsTest: PASS")
