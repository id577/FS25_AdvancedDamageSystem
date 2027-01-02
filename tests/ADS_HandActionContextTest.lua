dofile("scripts/ADS_Units.lua")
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
g_currentMission.hud.contextActionDisplay = display
hud.notificationPanel = nil
reset()
showWorkHint(nil)
assert(display.contextAction == nil, "opening self-service uses the input binding without a context prompt")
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
local blower = upvalue(hint, "getAirBlowerHint")
local blowerSpec = {}
local filter = {getAirFilterCleaningState = function() return {clogging = 0.7} end}
local filterHint, filterTitle = blower(filter, blowerSpec)
assert(filterHint == "ads_air_filter_clean_action" and filterHint == filterTitle)
assert(blowerSpec.actionHintIcon == "images/icons/service/consumables/airFilter.dds")
AdvancedDamageSystem = {getVehicleCapability = function() return true end}
local tractor = {spec_AdvancedDamageSystem = {radiatorClogging = 0.4}, getFullName = function() return "Lintrac 130" end}
local _, _, blowTitle, blowTarget = blower(tractor, {})
assert(blowTitle == "ads_action_blow_out" and blowTarget == "Lintrac 130")
local reload = upvalue(hint, "updateGreaseReloadPoint")
upvalue(reload, "findNearbyCartridges", function() return {} end)
local full = false
upvalue(reload, "findCartridgeTarget", function() return {} end)
upvalue(reload, "getCartridgeTier", function() return "ORIGINAL", 400 end)
upvalue(reload, "getTierName", function() return "Heavy grease" end)
upvalue(reload, "getBoxCartridgeCount", function() return 3 end)
adsHandTools.getGunGrease = function() return full and 400 or 120, 400, "ORIGINAL" end
local translations = {
    ads_hint_grease_reload = "Load cartridge: %s",
    ads_reload_cartridge_title = "Load cartridge", ads_reload_cartridge_stock = "In box: %d",
    ads_reload_cartridge_loss = "Discard %s", ads_unit_gram_short = "g"
}
g_i18n.getText = function(_, key) return translations[key] or key end
local tool = {["spec_ADS.adsHandTools"] = {toolKind = "greaseGun", isActive = true}}
assert(hint(tool) == nil, "reload uses a world marker")
local _, title, notice, blocked, _, _, _, reading = adsHandTools.getGreaseReloadPoint(tool)
assert(title == "Load cartridge" and notice == "Heavy grease" and not blocked)
assert(reading.summary == "In box: 3" and reading.caution == "Discard 120 g" and reading.amount == "400 g")
full = true
assert(hint(tool) == nil)
local _, _, fullNotice, fullBlocked = adsHandTools.getGreaseReloadPoint(tool)
assert(fullBlocked and fullNotice == "ads_grease_gun_full")


-- Warning text renders orange, and the next ordinary hint returns to paper.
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
function hud:drawActivityFrame() end
hud.notificationPanel = nil
ADS_Hud.setHandActionHint("Wrong size", nil, ADS_Hud.COLOR_HINT_WARNING)
hud:drawHandActionHint()
assert(renderedColor[1] == 1 and renderedColor[2] == 0.5 and renderedColor[3] == 0)
ADS_Hud.setHandActionHint("Ordinary explanation")
hud:drawHandActionHint()
assert(renderedColor[1] == 0.94 and renderedColor[2] == 0.89 and renderedColor[3] == 0.72)
ADS_Hud.clearHandActionHint()
assert(hud.handActionHintColor == nil)

-- A real context exposes the selected binding. The ADS card uses the same
-- resolution, preserves sentence case and never changes the native overlays.
reset()
hud.handActionContext = nil
ADS_Config = {HUD = {NOTIFICATION_FADE_IN_MS = 180, NOTIFICATION_FADE_OUT_MS = 140}}
screenWidth, screenHeight, hudScale = 3440, 1440, 1.25
g_screenWidth, g_screenHeight = screenWidth, screenHeight
function display:getPosition() return 0.5, 0.02 end
function icon:setPosition(x, y) self.x, self.y = x, y end
function icon:render() end
function drawFilledRect() end
local frames, lines, keys, measured, deleted = {}, {}, {}, 0, 0
function hud:drawActivityFrame(x, y, w, h, color, alpha)
    assert(math.abs(x + w * 0.5 - 0.5) < 1e-6 and w <= 392 * hudScale / screenWidth + 1e-6)
    frames[#frames + 1] = {y = y, h = h, alpha = alpha}
end
function getTextWidth(size, text)
    measured = measured + 1
    return size * #text * 0.45 * screenHeight / screenWidth
end
function renderText(x, y, size, text) lines[#lines + 1] = text end
local function newOverlay()
    return {
        setMinWidth = function(self, width) self.width = width end,
        getButtonWidth = function(self) return self.width end,
        setColor = function(self, r, g, b, a) self.alpha = a end,
        renderButton = function(self, key, x, y, height, colored)
            keys[#keys + 1] = {key = key, x = x, alpha = self.alpha}
        end,
        delete = function() deleted = deleted + 1 end
    }
end
ButtonOverlay, GlyphButtonOverlay = {new = newOverlay}, {new = newOverlay}
display.controls = {keys = {"X", "Ctrl"}, buttons = {}}
local function drawOil(dt)
    g_time = g_time + dt
    lines, keys = {}, {}
    ADS_Hud.showHandActionContext("Top up oil in Lintrac 130", "oil.dds", "primary", "Top up oil", nil, "Lintrac 130")
    display:draw()
end
drawOil(0)
drawOil(90)
assert(#lines == 2 and lines[1] == "Top up oil" and lines[2] == "Lintrac 130")
assert(keys[1].key == "Ctrl" and keys[2].key == "X" and keys[2].x > keys[1].x)
assert(frames[1].alpha > 0 and frames[1].alpha < 1 and keys[1].alpha == frames[1].alpha)
assert(math.abs(icon.width * screenWidth - 27 * hudScale) < 1e-6)
assert(math.abs(icon.height * screenHeight - 27 * hudScale) < 1e-6)
local count = measured
drawOil(90)
assert(measured == count and frames[2].alpha == 1 and frames[1].y < frames[2].y)
assert(renderedIcon == nil and display.iconOverlay == originalIcon)

local buttons = {"LB", "A"}
display.controls = {keys = {}, buttons = buttons, isComboButtonMapping = true}
drawOil(16)
assert(#keys == 1 and keys[1].key == buttons and keys[1].x == true, "use the resolved controller combo")
local twoLineHeight = frames[#frames].h
lines = {}
ADS_Hud.showHandActionContext("Clean air filter", "oil.dds", "primary", "Clean air filter")
display:draw()
assert(#lines == 1 and lines[1] == "Clean air filter" and frames[#frames].h < twoLineHeight)
lines = {}
ADS_Hud.showHandActionContext("Full hint", "oil.dds", "primary",
    "Top up the shared transmission and hydraulic oil reservoir", nil, "Lintrac 130")
display:draw()
assert(#lines == 3 and lines[1] .. " " .. lines[2] == "Top up the shared transmission and hydraulic oil reservoir")
assert(lines[3] == "Lintrac 130" and frames[#frames].h < 90 * hudScale / screenHeight)

-- The native context can reset before the last 140 ms of animation.
reset()
display.controls = nil
g_time = g_time + 70
hud:drawReleasedHandAction()
local fade = frames[#frames].alpha
assert(fade > 0 and fade < 1)
display.controls = {buttons = {}, keys = {"Y"}}
drawOil(16)
assert(frames[#frames].alpha > fade and frames[#frames].alpha < 1 and keys[1].key == "Y")
local before = #frames
g_currentMission.hud.ingameMessage = {getVisible = function() return true end}
display:draw()
assert(#frames == before and renderedIcon == nil)
g_currentMission.hud.ingameMessage = nil
drawOil(16)
drawOil(180)
before = #frames
display:setContext("primary", "attach", display.text, 2, display.actionText)
display:draw()
assert(renderedIcon == originalIcon and #frames == before and hud.handActionContext == nil)
reset()
drawOil(0)
drawOil(180)
reset()
g_time = g_time + 150
hud:drawReleasedHandAction()
assert(hud.handActionContext == nil)
-- Driver actions compete at their original medium priority. Losing either
-- before or after submission must leave the winning native display intact.
HUD.CONTEXT_PRIORITY.MEDIUM = 2
display.controls = {buttons = {}, keys = {"R", "Shift"}}
local function driverPrompt()
    ADS_Hud.showDriverActionContext("Oil · 42.5 l", "oil.dds", "refill", "Refill station from drum")
end
driverPrompt()
display:draw()
g_time = g_time + 180
lines, keys = {}, {}
driverPrompt()
submit()
display:draw()
assert(display.contextPriority == 2 and display.contextAction == "refill")
assert(lines[1] == "Refill station from drum" and lines[2] == "Oil · 42.5 l")
assert(keys[1].key == "Shift" and keys[2].key == "R")
lines = {}
ADS_Hud.showDriverActionContext(string.rep("Hydraulic oil ", 8) .. "HVLP 46 · 42.5 l", "oil.dds", "refill", "Refill station")
display:draw()
assert(lines[2]:find("... · 42.5 l", 1, true), "long fluid names retain the volume")
before = #frames
display:setContext("attach", "attach", "Implement", 3, "Attach")
display:draw()
assert(glyphAction == "attach" and #frames == before and not hud.handActionContext)
driverPrompt()
display:draw()
assert(glyphAction == "attach" and renderedIcon == originalIcon and #frames == before)
reset()
driverPrompt()
display:setContext("refill", "attach", "Fuel station", 2, "Refuel")
display:draw()
assert(renderedText == "FUEL STATION" and #frames == before and not hud.handActionContext)
hud:releaseGunControls()
assert(deleted == 2)
print("ADS_HandActionContextTest: passed")
