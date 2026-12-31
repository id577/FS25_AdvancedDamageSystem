-- Exercise the world pickup HUD with a projected EM100 and an installation box.
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16 / 9
dofile("scripts/ADS_Config.lua")
ADS_Config.HUD.SHOW_SERVICE_POINTS = true

local player = {rootNode = 1, isControlled = true,
    getHeldHandTool = function(self) return self.tool end,
    getAreHandsHoldingObject = function(self) return self.carrying == true end,
    getIsInVehicle = function() return false end}
local meter = {rootNode = 10, adsElectricityMeter = {x = 0, y = 1.5, z = 0}}
local distant = {rootNode = 20, adsElectricityMeter = {x = 15, y = 1.5, z = 0}}
local directory = "images/icons/service/portableEquipment/"
local carton = {rootNode = 30, adsInstallationBox = {node = 31, icon = directory .. "em100Mount.dds"}}
local nodes = {
    [1] = {0, 0.8, 1}, [2] = {0, 1.65, 1},
    [10] = {0, 1.5, 0}, [11] = {0.123, 1.488, 0.15},
    [12] = {0.068, 1.511, 0.132}, [13] = {0.029, 1.511, 0.132},
    [30] = {0.8, 0.9, 0}, [31] = {0.8, 0.9, 0}
}
function getWorldTranslation(node)
    assert(node ~= distant.rootNode, "filter fixed meters using the cached installation position")
    return unpack((assert(nodes[node], node)))
end
function getParent(node) return node == 31 and 30 or 0 end
local aimX, aimY, horizontalScale = 0, 0, 0.2
function project(x, y) return 0.5 + x * horizontalScale - aimX, 0.5 + y * 0.2 - aimY, 0.5 end
local blocked, cartonNearby = false, false
function raycastAll(_, _, _, _, _, _, _, callback, target)
    if blocked then target[callback](target, 99) end
end
function overlapSphere(_, _, _, _, callback, target)
    if cartonNearby then
        target[callback](target, 30)
        target[callback](target, 31)
    end
end
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16, DYNAMIC_OBJECT = 32}
g_localPlayer, g_currentMission = player, {getNodeObject = function(_, node) if node == 30 then return carton end end}
g_cameraManager = {getActiveCamera = function() return 2 end}
g_gui = {getIsGuiVisible = function() return false end}
g_i18n = {getText = function(_, key) return key end}
GuiUtils = {getUVs = function() return {} end}
RenderText = {ALIGN_CENTER = 1}
function setTextAlignment() end
function setTextBold() end
function setTextColor() end
function renderText() end
function getTextWidth() return 0.1 end

local drawn = {}
Overlay = {new = function(path)
    return {setUVs = function() end, setColor = function() end,
        setDimension = function(self, width, height) self.width, self.height = width, height end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        render = function(self)
            if path == "images/textures/ui/servicePointMarker.dds" and self.height <= 11 / 1080 then drawn.dot = true end
            if path:find("em100", 1, true) or path:find("fallback", 1, true) then
                assert(drawn[path] == nil, "each control draws one icon")
                drawn[path] = {x = self.x + self.width / 2, y = self.y + self.height / 2}
            end
        end}
end}

local access, opened, page, heldOutlet, heldAppliance = true, false, 1, nil, nil
local requests = {}
local function getHeldOutlet() return heldOutlet end
ADS_PowerOutlet = {outlets = {}, activeOutlets = {}, getHeldOutlet = getHeldOutlet,
    canRequest = function() return false end}
ADS_MainsCord = {appliances = {}, getHeld = function() return heldAppliance end,
    canRequest = function() return false end}
ADS_Canisters = {HAND_TOOL_SPEC_NAME = "proxy", canUsePickupPoint = function() return false end,
    getHeldByPlayer = function() end}
ADS_InstallationBox = {ICON = directory .. "fallback.dds", getControlKey = function() return "install" end,
    start = function(item) assert(item == carton); item.started = true end}
ADS_ElectricityMeter = {instances = {[meter] = true, [distant] = true}}
function ADS_ElectricityMeter.getControlKey(item, actingPlayer, action)
    assert(item ~= distant, "far meters must be filtered before checking individual controls")
    assert(item == meter and actingPlayer == player)
    if not ADS_ElectricityMeter.instances[item] or not access or player.tool ~= nil or player.carrying
        or heldOutlet ~= nil or heldAppliance ~= nil then return end
    if action == "door" then
        return opened and "close" or "open", 11, opened and 1 or 0,
            directory .. (opened and "em100Close.dds" or "em100Open.dds")
    end
    if opened and action == "menu" then return "menu", 12, page, directory .. "em100Menu.dds" end
    if opened and action == "reset" then return "reset", 13, page, directory .. "em100Reset.dds" end
end
ADS_ElectricityMeterEvent = {request = function(item, actingPlayer, action, expected)
    assert(item == meter and actingPlayer == player)
    requests[#requests + 1] = {action = action, expected = expected}
    if action == "door" then
        opened = not opened
        nodes[11] = opened and {-0.294, 1.488, 0.393} or {0.123, 1.488, 0.15}
    end
    return true
end}

dofile("gui/hud/ADS_ServicePointHud.lua")
local hud = ADS_ServicePointHud
local diameter = hud.getStationMarkerDiameter()
local function update()
    hud.updatePickupPoints(player)
    drawn = {}
    hud.draw()
end
local function focusIcon(marker, label)
    aimX, aimY = aimX + marker.x - 0.5, aimY + marker.y - 0.5
    update()
    local point = hud.getWorldControlFocus(player, true)
    assert(point and point.label == label, "the rendered icon must receive focus at its center")
    assert(math.abs(point.x - 0.5) < 1e-8 and math.abs(point.y - 0.5) < 1e-8)
    return point
end
local function checkSpacing()
    local menu = assert(drawn[directory .. "em100Menu.dds"])
    local reset = assert(drawn[directory .. "em100Reset.dds"])
    local door = assert(drawn[directory .. "em100Close.dds"])
    local function distance(a, b)
        return math.sqrt(((a.x - b.x) * g_screenAspectRatio)^2 + (a.y - b.y)^2)
    end
    local _, buttonY = project(getWorldTranslation(12))
    assert(menu.y + diameter / 2 < buttonY and reset.y + diameter / 2 < buttonY,
        "button markers leave the LCD above the row clear")
    assert(distance(menu, reset) > diameter and distance(door, menu) > diameter and distance(door, reset) > diameter,
        "the three hit circles have positive clearance")
    return menu, reset, door
end

update()
assert(not drawn[directory .. "em100Open.dds"] and drawn.dot,
    "a lone off-axis meter control stays visible as a dot")
aimY = 0.25
update()
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
update()
local door = assert(drawn[directory .. "em100Open.dds"])
assert(not drawn[directory .. "em100Menu.dds"] and not drawn[directory .. "em100Reset.dds"])
local point = focusIcon(door, "open")
blocked = true
hud.activateWorldControl(player, point, "open", nil, nil, 0)
assert(#requests == 0, "an obstacle appearing during the press cancels release")
blocked = false
hud.activateWorldControl(player, point, "open", nil, nil, 0)
assert(opened and requests[1].action == "door" and requests[1].expected == 0)

-- The click forces a new scan so the other controls can appear in the same tick.
update()
local menu, reset, latch = checkSpacing()
local latchX, latchY = project(getWorldTranslation(11))
assert(math.abs(latch.x - latchX) < 1e-8 and math.abs(latch.y - latchY) < 1e-8,
    "the open marker follows the latch as it swings left")
point = focusIcon(menu, "menu")
local observedPage = point.expected
page = 2
hud.activateWorldControl(player, point, "menu", nil, nil, observedPage)
assert(#requests == 1, "a stale page cannot be submitted after release")
hud.activateWorldControl(player, point, "menu", nil, nil, page)
assert(requests[2].action == "menu" and requests[2].expected == page)

-- Compress the horizontal projection until the latch would sit over the buttons.
horizontalScale, g_screenAspectRatio = 0.01, 21 / 9
update()
menu, reset, latch = checkSpacing()
point = focusIcon(reset, "reset")
access = false
hud.activateWorldControl(player, point, "reset", nil, nil, page)
assert(#requests == 2, "permissions are rechecked on release")
access = true
hud.activateWorldControl(player, point, "reset", nil, nil, page)
assert(requests[3].action == "reset")
point = focusIcon(assert(drawn[directory .. "em100Close.dds"]), "close")
hud.activateWorldControl(player, point, "close", nil, nil, 1)
assert(not opened and requests[4].action == "door" and requests[4].expected == 1)
update()
assert(not drawn[directory .. "em100Menu.dds"] and not drawn[directory .. "em100Reset.dds"])

local function expectHidden()
    update()
    assert(hud.getWorldControlFocus(player) == nil and next(drawn) == nil)
end
player.tool = {}
expectHidden()
player.tool, player.carrying = nil, true
expectHidden()
player.carrying, heldOutlet = false, {}
expectHidden()
heldOutlet, heldAppliance = nil, {}
expectHidden()
heldAppliance = nil
ADS_ElectricityMeter.instances[meter] = nil
g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
expectHidden()

cartonNearby = true
g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
expectHidden()
local wrench = {}
ADS_PlayerWorkshop = {isImpactWrench = function(tool) return tool == wrench end}
player.tool = wrench
update()
point = focusIcon(assert(drawn[carton.adsInstallationBox.icon]), "install")
assert(point.kind == "boxMount" and point.item == carton)
assert(hud.getFocus() == carton and hud.startAction(player))
assert(carton.started)
carton.adsInstallationBox.icon = nil
hud.clearPickupPoints()
update()
assert(drawn[ADS_InstallationBox.ICON], "other installation boxes use their existing fallback icon")
