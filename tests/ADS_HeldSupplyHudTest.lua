-- Real ADS grips and HUD with an offline renderer. The supply is selected by
-- the local player, independently of native hand-tool draw callback order.
local function noop() end
g_currentModName, g_currentModDirectory, g_time = "ADS", "", 0
g_screenWidth, g_screenHeight = 1920, 1080
g_hudAnchorRight, g_hudAnchorBottom = 0.965, 0.04
local visible, occupied, held = false, 0, nil
g_currentMission = {hud = {isVisible = true, infoDisplay = {getDisplayHeight = function() return occupied end}}}
g_gui = {getIsGuiVisible = function() return visible end}
g_localPlayer = {getHeldHandTool = function() return held end, getIsInVehicle = function() return false end}
local texts = {ads_unit_fl_oz = "fl oz", ads_unit_ml_short = "ml", ads_vs_unit_l = "L",
    ads_activity_source_grease_gun_empty = "Grease gun empty", ads_supply_load_cartridge = "Load a cartridge",
    ads_unit_gram_short = "g", ads_supply_pan_full = "%s · Pan full"}
g_i18n = {getText = function(_, key) return texts[key] or key end}
local names = {"Motor oil (Original)", "Used coolant", "Diesel"}
g_fillTypeManager = {getFillTypeByIndex = function(_, id) return {title = names[id]} end}
FillType = {UNKNOWN = 0}
Class = function(class) return {__index = class} end
InputHelpDisplay, Vehicle, SpeedMeterDisplay = {drawInputHelpElement = noop}, {showInfo = noop}, {draw = noop}
Utils = {appendedFunction = noop, overwrittenFunction = noop}
RenderText = {ALIGN_LEFT = 1, VERTICAL_ALIGN_BOTTOM = 2, VERTICAL_ALIGN_MIDDLE = 3}
setTextBold, setTextColor, setTextVerticalAlignment, setTextAlignment = noop, noop, noop, noop
local scale, measures, labels, frame, bars = 1, 0, {}, nil, {}
function getTextWidth(size, text)
    measures = measures + 1
    return #text * size * 0.53 * g_screenHeight / g_screenWidth
end
function renderText(x, y, size, text)
    assert(x >= frame.left and x + getTextWidth(size, text) <= g_hudAnchorRight + 0.00001)
    measures = measures - 1
    assert(y > frame.bottom and y < frame.top)
    labels[text] = true
end
function drawFilledRect(x, y, w, h) bars[#bars + 1] = w end
local icon = {setPosition = noop, setDimension = noop, setColor = noop, render = noop}
Overlay = {new = function(path)
    local file = assert(io.open(path, "rb"))
    file:close()
    return icon
end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Units.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_DrainPanHandTool.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("gui/hud/ADS_Hud.lua")
local hud = setmetatable({modDirectory = "", activityIcons = {}}, {__index = ADS_Hud})
function hud:scalePixelValuesToScreenVector(w, h) return w * scale / g_screenWidth, h * scale / g_screenHeight end
function hud:scalePixelToScreenHeight(n) return n * scale / g_screenHeight end
function hud:drawActivityFrame(x, y, w, h, color, alpha)
    assert(x > 0.5 and math.abs(x + w - g_hudAnchorRight) < 0.00001)
    frame = {left = x, bottom = y, top = y + h, amber = color == ADS_Hud.TOOL_WARNING_COLOR, alpha = alpha}
end
local function draw(ms)
    labels, frame, bars = {}, nil, {}
    g_time = g_time + (ms or 16)
    hud:drawHeldSupply()
end
local item = {liters = 6.4, content = 1, spec_fillUnit = {fillUnits = {}},
    getFillUnitFillLevel = function(self) return self.liters end,
    getFillUnitFillType = function(self) return self.content end,
    getFillUnitCapacity = function(self) return self.capacity end}
local grip = {canPour = true, vehicle = item, capacity = 10, fillLevel = 5.2}
local owner = g_localPlayer
local proxy = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = grip, getCarryingPlayer = function() return owner end,
    getIsHeld = function() return true end, getCanisterVehicle = function() return item end}
held = proxy
draw()
assert(not frame)
draw(80)
assert(frame.alpha > 0 and frame.alpha < 1 and not frame.amber)
draw(160)
assert(labels["Motor oil"] and labels.Original and labels["6.4"] and labels[" / 10 L"])
assert(math.abs(bars[2] / bars[1] - 0.64) < 0.00001)
local bottom = frame.bottom
measures, occupied = 0, 0.27
draw()
assert(measures == 0 and frame.bottom >= bottom + occupied, "reuse the layout above native info boxes")
grip.isPouring = true
draw()
assert(labels["5.2"], "use the synchronized amount while pouring")
grip.isPouring, item.liters = false, 0
draw()
assert(frame.amber and labels.ads_canister_pour_empty and not labels.Original and #bars == 1)
item.liters, item.content, scale = 8, 3, 1.5
draw()
assert(not frame.amber and labels.Diesel and not labels.Original)

grip.canPour, grip.isToolProxy = false, true
local hand = {toolKind = "greaseGun", isActive = true, gunGreaseKnown = true, gunGrams = 75, gunTierIndex = 3}
proxy["spec_ADS.adsHandTools"] = hand
ADS_Consumables = {getGreaseTierByFillType = function() return "ORIGINAL" end}
item.capacity = 400
draw()
draw(250)
assert(labels.ads_grease_type_premium and labels["75"] and labels[" / 400 g"], "prefer the remote gun stream")
hand.gunGrams = 0
draw()
assert(frame.amber and labels["Grease gun empty"] and labels["Load a cartridge"] and #bars == 0)
hand.isLeverOiler, item.capacity, item.liters = true, 300, 0
g_fillTypeManager.getFillTypeIndexByName = function() return 7 end
draw()
draw(250)
assert(labels.ads_lever_oiler_name and labels["0"] and labels[" / 300 ml"] and frame.amber)
ADS_Config.HUD.UNIT_SYSTEM = 2
draw()
assert(labels["0.00"] and labels[" / 10.1 fl oz"])
ADS_Config.HUD.UNIT_SYSTEM = 3
draw()
assert(labels["0.00"] and labels[" / 10.6 fl oz"])
ADS_Config.HUD.UNIT_SYSTEM = 1
hand.isLeverOiler, hand.toolKind, item.capacity, item.liters = false, "chainOilBottle", 500, 330
draw()
draw(250)
assert(labels.ads_filltype_chain_oil and labels["330"] and labels[" / 500 ml"])

proxy["spec_ADS.adsHandTools"], proxy["spec_ADS.adsDrainPanHandTool"] = nil, {}
ADS_DrainPan = {isPan = function(v) return v == item end}
item.content, item.liters, item.capacity = 2, 0, 18
draw()
draw(250)
assert(labels.ads_supply_pan_empty and not frame.amber)
item.liters = 18
draw()
assert(frame.amber and labels["Used coolant · Pan full"] and bars[1] == bars[2])
item.liters = 10
draw()
assert(labels["Used coolant"] and not frame.amber)
held, g_localPlayer.currentHandTool = nil, proxy
draw()
draw(70)
assert(frame.alpha > 0 and frame.alpha < 1)
draw(100)
assert(not frame and not hud.heldSupply, "an old currentHandTool cannot override empty hands")
held, owner = proxy, {}
draw()
assert(not hud.heldSupply)
owner = g_localPlayer
draw()
visible = true
draw(200)
assert(not hud.heldSupply and not frame)
visible, g_isDedicatedServer = false, true
g_localPlayer.getHeldHandTool = function() error("headless server must never inspect the local grip") end
draw()
