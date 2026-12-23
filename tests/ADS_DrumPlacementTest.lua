-- The silhouette follows the crosshair, within reach of the trolley, until the click.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
local requested, denied, hint, released = nil, 0, nil, 0
local blocked, canChoose = nil, true
local trolley = {rootNode = {x = 10, y = 1, z = 20}}
ADS_OilBarrels = {MODE_GROUND = 6,
    canChooseGround = function(item) return item == trolley and canChoose end,
    getGroundFloor = function(_, x, z)
        assert(math.sqrt((x - 10) ^ 2 + (z - 20) ^ 2) <= 2.0001)
        if blocked then return nil, blocked end
        return 1.05
    end,
    getTransferContents = function() return 7, 140 end,
    getDrumText = function(fillType, liters) return fillType .. ", " .. liters end,
    requestGroundUnload = function(...) requested = {...} end}
ADS_ServicePointHud = {playDenied = function() denied = denied + 1 end}
ADS_Hud = {showHandActionContext = function(text) hint = text end}
InputAction = {ACTIVATE_HANDTOOL = "primary"}
g_i18n = {getText = function(_, key) return key end}
local guiVisible = false
g_gui = {getIsGuiVisible = function() return guiVisible end}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x * x + z * z) end}
-- The game puts the scene nodes of the file directly under the loaded root.
local file = assert(io.open("objects/oilBarrel/drumGhost.i3d", "r"))
local scene = file:read("*a"):match("<Scene>(.-)</Scene>")
file:close()
assert(scene:match('^%s*<Shape name="free"[^>]*/>%s*<Shape name="blocked"[^>]*/>%s*$'), "both silhouettes are scene nodes")
local free, bad = {}, {}
local ghost = {free, bad}
g_i3DManager = {loadSharedI3DFile = function(_, name) assert(name == "objects/oilBarrel/drumGhost.i3d"); return ghost, 5 end,
    releaseSharedI3DFile = function(_, id) assert(id == 5); released = released + 1 end}
function getRootNode() return 0 end
function link() end
function delete(node) assert(node == ghost) end
function getChildAt(node, index) return node[index + 1] end
function setVisibility(node, visible) node.visible = visible end
function setWorldTranslation(node, x, y, z) node.x, node.y, node.z = x, y, z end
function getWorldTranslation(node) return node.x, node.y, node.z end
local ray, held, driving = nil, nil, false
g_localPlayer = {rootNode = {x = 10, y = 1, z = 17}, targeter = {getLastLookRay = function() return unpack(ray) end},
    getIsInVehicle = function() return driving end, getHeldHandTool = function() return held end,
    getAreHandsHoldingObject = function() return false end}
local function near(a, b) assert(math.abs(a - b) < 1e-6, a .. " ~= " .. b) end
local function lookAt(x, y, z)
    local dx, dy, dz = x - 10, y - 2.7, z - 17
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    ray = {10, 2.7, 17, dx / length, dy / length, dz / length}
end
dofile("scripts/items/ADS_DrumPlacement.lua")
local P = ADS_DrumPlacement
P.update()
assert(not P.isActive() and not P.confirm() and ghost.visible == nil)

lookAt(11.2, 1, 19.5)
assert(P.start(trolley) and P.isActive() and ghost.visible and free.visible and not bad.visible)
near(ghost.x, 11.2); near(ghost.y, 1.05); near(ghost.z, 19.5)
lookAt(10, 1, 40) -- far away: the edge of the range in that direction
P.update()
near(ghost.x, 10); near(ghost.z, 22)
assert(hint == "7, 140")
lookAt(12, 5, 20) -- at the sky
P.update()
near(math.sqrt((ghost.x - 10) ^ 2 + (ghost.z - 20) ^ 2), 2)

-- A blocked spot turns red and refuses the click, the choice goes on.
lookAt(9, 1, 18.6)
blocked = "object"
P.update()
assert(bad.visible and not free.visible and hint == "ads_drum_place_blocked")
near(ghost.y, 1)
assert(not P.confirm() and denied == 1 and P.isActive() and requested == nil)
blocked = nil
assert(P.confirm() and not P.isActive() and not ghost.visible)
assert(requested[1] == trolley); near(requested[2], 9); near(requested[3], 18.6)

-- Walking away, a tool in the hands, a vehicle, a menu or a moving trolley end it.
local function ends(change, restore)
    assert(P.start(trolley))
    change()
    P.update()
    assert(not P.isActive() and not ghost.visible)
    assert(not P.start(trolley))
    restore()
end
ends(function() g_localPlayer.rootNode.z = 15.5 end, function() g_localPlayer.rootNode.z = 17 end)
ends(function() held = {} end, function() held = nil end)
ends(function() driving = true end, function() driving = false end)
ends(function() guiVisible = true end, function() guiVisible = false end)
ends(function() canChoose = false end, function() canChoose = true end)
assert(P.start(trolley))
P.reset()
assert(not P.isActive() and released == 1)
print("ADS_DrumPlacementTest: passed")
