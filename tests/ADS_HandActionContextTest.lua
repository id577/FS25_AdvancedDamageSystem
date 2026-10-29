-- Native bottom context arbitration and ADS icon ownership. The gameplay
-- callbacks remain unchanged; explanations keep using the ADS hint panel.
unpack = table.unpack or unpack
g_currentModDirectory = ""
g_time = 100
HUDDisplay = {}
function Class() return {} end
Vehicle = {showInfo = function() end}
SpeedMeterDisplay = {draw = function() end}
InputHelpDisplay = {drawInputHelpElement = function() end}
HUD = {CONTEXT_PRIORITY = {LOW = 1}, COLOR = {ACTIVE = {0.529, 0.706, 0, 1}}}
Utils = {
    appendedFunction = function(first) return first end,
    overwrittenFunction = function(first, replacement)
        return function(self, ...) return replacement(self, first, ...) end
    end
}
function utf8ToUpper(text) return string.upper(text) end

local originalIcon = {width = 0.064, height = 0.048}
local renderedIcon, glyphAction, renderedText
ContextActionDisplay = {CONTEXT_ICON = {ATTACH = "attach"}}
function ContextActionDisplay:draw()
    renderedIcon = self.iconOverlay
    glyphAction = self.contextAction
    renderedText = self.text
end
local display = setmetatable({iconOverlay = originalIcon, contextPriority = -math.huge}, {__index = ContextActionDisplay})
local screenWidth, screenHeight, hudScale = 1920, 1080, 1
function display:scalePixelValuesToScreenVector(width, height)
    return width * hudScale / screenWidth, height * hudScale / screenHeight
end
function display:setContext(action, icon, text, priority, title)
    assert(icon == "attach")
    if priority >= self.contextPriority then
        self.contextAction, self.text, self.actionText = action, utf8ToUpper(text), utf8ToUpper(title)
        self.contextPriority = priority
    end
end
local icon = {}
function icon:setDimension(width, height) self.width, self.height = width, height end
function icon:setColor(...) self.color = {...} end
local hud
dofile("gui/hud/ADS_Hud.lua")
hud = setmetatable({}, {__index = ADS_Hud})
function hud:getModIcon(path) assert(path == "oil.dds"); return icon end
ADS_Main = {hud = hud}
g_currentMission = {hud = {contextActionDisplay = display}}
local function reset()
    display.contextPriority = -math.huge
    display.contextAction, display.text, display.actionText = nil, nil, nil
    renderedIcon, glyphAction, renderedText = nil, nil, nil
end
local function submit()
    ADS_Hud.showHandActionContext("Top up oil in tractor", "oil.dds", "primary", "Pour")
end

submit()
display:draw()
assert(glyphAction == "primary" and renderedText == "TOP UP OIL IN TRACTOR")
assert(renderedIcon == icon and display.iconOverlay == originalIcon, "native overlay must be restored")
for _, resolution in ipairs({{1920, 1080}, {2560, 1440}, {3440, 1440}, {1080, 1920}}) do
    screenWidth, screenHeight = resolution[1], resolution[2]
    for _, scale in ipairs({0.75, 1, 1.5}) do
        hudScale = scale
        display:draw()
        local pixelWidth, pixelHeight = icon.width * screenWidth, icon.height * screenHeight
        assert(math.abs(pixelWidth - pixelHeight) < 0.000001, "ADS icon must be square in pixels")
        assert(math.abs(pixelHeight - 48 * scale) < 0.000001, "native HUD scale must apply")
        assert(display.iconOverlay == originalIcon, "native overlay must be restored at every scale")
    end
end
for index, channel in ipairs(HUD.COLOR.ACTIVE) do assert(icon.color[index] == channel) end

-- Both orders of submission must retain higher-priority native actions.
display:setContext("refuel", "attach", "Fuel station", 2, "Refuel")
display:draw()
assert(renderedIcon == originalIcon and glyphAction == "refuel")
submit()
display:draw()
assert(renderedIcon == originalIcon and glyphAction == "refuel")

-- Even the same input action must not inherit an ADS icon on another target.
reset()
submit()
display:setContext("primary", "attach", "Other target", 1, "Other action")
display:draw()
assert(renderedIcon == originalIcon)

-- Restrictions remain independent of the actionable native context.
reset()
ADS_Hud.setHandActionHint("Old grease will be discarded", "oil.dds")
submit()
assert(hud.handActionHint == "Old grease will be discarded")
assert(display.contextAction == "primary")
ADS_Hud.clearHandActionHint()
assert(hud.handActionHint == nil)

for _, field in ipairs({"fieldInspectionActivityProgress", "handActivity", "canisterPourDisplayCache"}) do
    reset()
    hud[field] = field == "fieldInspectionActivityProgress" and 0 or {}
    submit()
    assert(display.contextAction == nil, field .. " must suppress action prompts")
    hud[field] = nil
end
reset()
hud.notificationPanel = {isVisible = true, text = "Warning", endTime = 200}
submit()
assert(display.contextAction == nil)
g_time = 201
submit()
assert(display.contextAction == "primary")
reset()
submit()
g_currentMission.hud.contextActionDisplay = nil
submit() -- Safe while the HUD is being torn down.

local function upvalue(fn, wanted, replacement)
    for index = 1, math.huge do
        local name, value = debug.getupvalue(fn, index)
        assert(name ~= nil, "Missing upvalue " .. wanted)
        if name == wanted then
            if replacement ~= nil then debug.setupvalue(fn, index, replacement) end
            return value
        end
    end
end

-- Exercise the real self-repair selection without simulating the entire
-- player targeting system. These locals are reached through its input hook.
PlayerInputComponent = {update = function() end}
HandTool = {}
InputAction = {ADS_FIELD_INSPECTION = "selfRepair", ACTIVATE_HANDTOOL = "primary"}
g_i18n = {getText = function(_, key) return key end}
dofile("scripts/input/ADS_PlayerInput.lua")
local update = upvalue(PlayerInputComponent.update, "replacement")
local showWorkHint = upvalue(update, "adsShowWorkHint")
local target = {getFullName = function() return "Tractor" end}
upvalue(showWorkHint, "adsInspectionVehicle", target)
g_currentMission.hud.contextActionDisplay = display
hud.notificationPanel = nil
reset()
showWorkHint(nil)
assert(display.contextAction == "selfRepair")
assert(display.actionText == "ADS_SELF_REPAIR_HOLD_TO_OPEN")
assert(hud.handActionHint == nil)
local order = {hasProgress = false, hold = {}}
ADS_PlayerWorkshop = {
    getRunningSelfServiceOrder = function() return order end,
    hasWorkProgress = function(value) return value.hasProgress end
}
ADS_Workshop = {formatHoldStatus = function() return "Parts too far away" end}
reset()
showWorkHint(target)
assert(display.contextAction == "primary" and display.actionText == "ADS_SELF_REPAIR_START_WORK")
order.hasProgress = true
reset()
showWorkHint(target)
assert(display.contextAction == "primary" and display.actionText == "ADS_SELF_REPAIR_RESUME_WORK")
assert(hud.handActionHint == "Parts too far away")
upvalue(showWorkHint, "adsSelfRepairBlockText", "Toolbox required")
reset()
showWorkHint(target)
assert(display.contextAction == nil and hud.handActionHint == "Toolbox required")

-- Reload availability and its warnings must travel to separate displays.
g_currentModName = "ADS"
dofile("scripts/items/ADS_HandTools.lua")
local refresh = upvalue(adsHandTools.onUpdate, "updateActionHint")
local hint = upvalue(refresh, "getActionHintText")
local reload = upvalue(hint, "getReloadHint")
local full = false
upvalue(reload, "findCartridgeTarget", function() return {} end)
upvalue(reload, "isGunFullOf", function() return full end)
upvalue(reload, "getCartridgeTier", function() return "original" end)
upvalue(reload, "getTierName", function() return "Heavy grease" end)
upvalue(reload, "getBoxCartridgeCount", function() return 3 end)
adsHandTools.getGunGrease = function() return 120, 400, "original" end
local translations = {
    ads_hint_grease_reload = "Load cartridge: %s",
    ads_hint_grease_reload_box = "(box: %d)",
    ads_hint_grease_reload_discard = "(discard %d g)"
}
g_i18n.getText = function(_, key) return translations[key] or key end
local tool = {["spec_ADS.adsHandTools"] = {toolKind = "greaseGun"}}
local action, notice = hint(tool)
assert(action == "Load cartridge: Heavy grease")
assert(notice == "(box: 3) (discard 120 g)")
full = true
action, notice = hint(tool)
assert(action == nil and notice == "ads_grease_gun_full")

-- Size warnings reuse the installation rule, not a separate UI comparison.
dofile("scripts/core/ADS_Consumables.lua")
ADS_VehicleProfile = {getConsumableGrade = function(vehicle) return vehicle.grade end}
ADS_Consumables.isConsumableApplicable = function(vehicle) return vehicle.applicable ~= false end
ADS_Consumables.isConsumableInstalled = function() return false end
ADS_ConsumablePack = {getPartState = function(part) return part end}
dofile("scripts/items/ADS_Canisters.lua")
local part = {targetId = "battery", grade = "S"}
local proxySpec = {vehicle = part, canPour = false, actionTargetTimer = 0}
local proxy = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = proxySpec, raiseActive = function() end}
local vehicle = {grade = "M", getFullName = function() return "Tractor" end}
local partIcon
for _, partId in ipairs({"battery", "airFilter"}) do
    part.targetId = partId
    action, partIcon, notice = ADS_Canisters.getInstallHint(proxy, vehicle)
    assert(action == nil and notice:find("ads_part_install_wrong_grade", 1, true))
    local nameKey = partId == "battery" and "ads_ws_consumable_battery" or "ads_ws_consumable_air_filter"
    assert(notice:find(nameKey, 1, true), "warning must identify the held part")
    part.grade = "m"
    action, partIcon, notice = ADS_Canisters.getInstallHint(proxy, vehicle)
    assert(action ~= nil and notice == nil, "matching normalized grade must clear the warning")
    part.grade = "S"
end
action, partIcon, notice = ADS_Canisters.getInstallHint(proxy, nil)
assert(action == nil and notice == nil, "looking away must clear the warning")
vehicle.applicable = false
action, partIcon, notice = ADS_Canisters.getInstallHint(proxy, vehicle)
assert(action == nil and notice == nil, "unrelated vehicles must not show a size warning")
vehicle.applicable = true

-- The existing target timer carries and clears the cached warning.
dofile("scripts/items/ADS_CanisterHandTool.lua")
local refreshTarget = upvalue(adsCanisterHandTool.onUpdate, "updatePrimaryActionTarget")
ADS_Canisters.findInstallTarget = function() return vehicle end
refreshTarget(proxy, 200)
assert(proxySpec.actionHintText == nil and proxySpec.actionNoticeText ~= nil)
part.grade = "M"
refreshTarget(proxy, 200)
assert(proxySpec.actionHintText ~= nil and proxySpec.actionNoticeText == nil)
part.grade = "S"
refreshTarget(proxy, 200)
ADS_Canisters.findInstallTarget = function() return nil end
refreshTarget(proxy, 200)
assert(proxySpec.actionNoticeText == nil)

-- Warning text renders orange, and the next ordinary hint returns to white.
local currentColor, renderedColor
RenderText = {ALIGN_LEFT = 0, VERTICAL_ALIGN_MIDDLE = 1, VERTICAL_ALIGN_BOTTOM = 2}
function setTextColor(...) currentColor = {...} end
function setTextBold() end
function setTextAlignment() end
function setTextVerticalAlignment() end
function getTextWidth(size, text) return size * #text * 0.4 end
function renderText() renderedColor = currentColor end
function hud:scalePixelToScreenHeight(value) return value / 1080 end
function hud:scalePixelToScreenWidth(value) return value / 1920 end
function hud:drawPanelBackground() end
hud.notificationPanel = nil
ADS_Hud.setHandActionHint("Wrong size", nil, ADS_Hud.COLOR_HINT_WARNING)
hud:drawHandActionHint()
assert(renderedColor[1] == 1 and renderedColor[2] == 0.5 and renderedColor[3] == 0)
ADS_Hud.setHandActionHint("Ordinary explanation")
hud:drawHandActionHint()
assert(renderedColor[1] == 1 and renderedColor[2] == 1 and renderedColor[3] == 1)
ADS_Hud.clearHandActionHint()
assert(hud.handActionHintColor == nil)
print("ADS_HandActionContextTest: passed")
