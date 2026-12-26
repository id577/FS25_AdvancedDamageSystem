-- Delivery hose integration: real cable lifecycle with a small scene/API mock.
-- Run: python tests/run_tests.py ADS_OilGunHoseTest.lua
g_currentModName = "ADS"
g_currentModDirectory = "mod/"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_HandTools.lua")

local nodes, nextNode, loads, releases = {}, 0, {}, {}
local function node(name, parent, x, y, z)
    nextNode = nextNode + 1
    nodes[nextNode] = { name = name, parent = parent, children = {},
        x = x or 0, y = y or 0, z = z or 0, shader = {} }
    if parent ~= nil then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
local root = node("root")
function getRootNode() return root end
function entityExists(id) return nodes[id] ~= nil end
function getName(id) return nodes[id].name end
function getParent(id) return nodes[id] and nodes[id].parent or 0 end
function getNumOfChildren(id) return #nodes[id].children end
function getChildAt(id, index) return nodes[id].children[index + 1] end
function delete(id)
    if nodes[id] == nil then return end
    for _, child in ipairs(nodes[id].children) do delete(child) end
    nodes[id] = nil
end
function clone(id) return node(nodes[id].name) end
function link(parent, id) nodes[id].parent = parent end
function getWorldTranslation(id) return nodes[id].x, nodes[id].y, nodes[id].z end
function setTranslation(id, x, y, z) nodes[id].x, nodes[id].y, nodes[id].z = x, y, z end
function setVisibility(id, visible) nodes[id].visible = visible end
function localDirectionToWorld(id, x, y, z) return unpack(nodes[id].direction or {x, y, z}) end
function setDirection(id, dx, dy, dz, ux, uy, uz)
    local length = math.sqrt(dx*dx+dy*dy+dz*dz)
    local z = {dx/length,dy/length,dz/length}
    local x = {uy*z[3]-uz*z[2],uz*z[1]-ux*z[3],ux*z[2]-uy*z[1]}
    length = math.sqrt(x[1]^2+x[2]^2+x[3]^2)
    for i = 1, 3 do x[i] = x[i]/length end
    local y = {z[2]*x[3]-z[3]*x[2],z[3]*x[1]-z[1]*x[3],z[1]*x[2]-z[2]*x[1]}
    nodes[id].basis = {x,y,z}
end
function worldToLocal(id, x, y, z)
    local n = nodes[id]
    x, y, z = x-n.x, y-n.y, z-n.z
    if n.basis == nil then return x,y,z end
    local b = n.basis
    return x*b[1][1]+y*b[1][2]+z*b[1][3],
        x*b[2][1]+y*b[2][2]+z*b[2][3], x*b[3][1]+y*b[3][2]+z*b[3][3]
end
function setShaderParameter(id, name, a, b, c, d)
    for _, v in ipairs({a, b, c, d}) do
        assert(v == v and math.abs(v) < math.huge, "finite shader coordinates")
    end
    nodes[id].shader[name] = {a, b, c, d}
end
Utils = { getFilename = function(path, base)
    return path:sub(1, 1) == "$" and path or base .. path
end }
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end }
Logging = { warning = function() end }
local raycasts, terrainHeight = 0, 0
function raycastAll() raycasts = raycasts + 1 end
g_terrainNode = 1
function getTerrainHeightAtWorldPos() return terrainHeight end
local failLoad = false
g_i3DManager = {
    loadSharedI3DFile = function(_, filename)
        loads[filename] = (loads[filename] or 0) + 1
        if failLoad then return 0, -1 end
        local r = node("asset")
        if filename == ADS_Config.CABLES.MESH_FILES.hose then
            node("_20mm_1m", node("_20mm", r))
        else
            node("cableStraight", r)
            node("cableCoil", r)
        end
        return r, r
    end,
    releaseSharedI3DFile = function(_, request)
        releases[request] = (releases[request] or 0) + 1
        assert(releases[request] == 1, "each shared load released once")
    end
}
dofile("scripts/items/ADS_Cables.lua")

local specName = "spec_ADS.adsOilGunHandTool"
local dispenserSpec = "spec_ADS.adsOilDispenser"
g_localPlayer = {rootNode = node("player")}
I3DUtil = { indexToObject = function(_, key, mappings) return mappings[key] end }
ADS_OilBarrels = {
    DISPENSER_SPEC = dispenserSpec,
    getGunTrolley = function(tool) return tool.trolley end,
    getGunFluid = function() return nil, 0 end,
    showMeter = function() end,
    wakeDispenserDisplay = function() end,
    updateGunPourClient = function() end,
    updateGunPourServer = function() end,
    stopGunPourServer = function() end,
    requestGunPourStop = function() end,
    getGunPourHint = function() end
}
dofile("scripts/items/ADS_OilGunHandTool.lua")
local M = ADS_OilGunHandTool
local pump = node("pump", nil, 0.12, 0.43, -0.28)
local inlet = node("inlet", nil, 2, 1.2, 0)
nodes[pump].direction = {1, 0, 0}
nodes[inlet].direction = {0, -0.6855, -0.7267}
local trolley = {[dispenserSpec] = {hoseNode = pump}}
local function tool(isClient, owner)
    local t = {isClient = isClient, isServer = not isClient, held = true,
        components = {}, i3dMappings = {hoseEnd = inlet}, trolley = trolley,
        activeCalls = 0,
        getNextDirtyFlag = function() return 1 end,
        getCarryingPlayer = function() return owner end,
        getIsHeld = function(self) return self.held end,
        raiseActive = function(self) self.activeCalls = self.activeCalls + 1 end}
    M.onLoad(t)
    return t
end
local function update(t)
    M.onUpdate(t, 16)
    ADS_Cables.update(16)
end

local localTool = tool(true, g_localPlayer)
ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED = false
M.onHeldStart(localTool)
update(localTool)
assert(localTool[specName].hose == nil and next(loads) == nil, "disabled hose loads no visual resources")
ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED = true
M.onHeldStart(localTool)
update(localTool)
local hose = localTool[specName].hose
assert(hose and hose.kind == ADS_Cables.KIND.HOSE and hose.radius == 0.01)
assert(hose.retractable and #hose.nodes == 6, "adaptive hose uses six smooth spans")
assert(hose.length > 1.8 and hose.length < 3, "only the required length is paid out")
assert(ADS_Cables.getNumCables() == 1)
local nativeFile = ADS_Config.CABLES.MESH_FILES.hose
assert(loads[nativeFile] == 1, "all hose segments share one native asset load")
for _, id in ipairs(hose.nodes) do
    assert(nodes[id].name == "_20mm_1m", "uses the actual vanilla hose mesh")
    assert(nodes[id].shader.uvScale[2] == 0.125, "plain rubber atlas strip")
    assert(nodes[id].shader.colorScale[1] == 1, "native black rubber is not tinted twice")
end
setTranslation(inlet, 4, 0.9, 1)
setTranslation(pump, 0.5, 0.6, -1)
for i = 1, 60 do update(localTool) end
assert(hose.spans[1].ax == 0.5 and hose.spans[1].ay == 0.6 and hose.spans[1].az == -1, "moving pump endpoint")
assert(hose.spans[6].bx == 4 and hose.spans[6].bz == 1, "moving gun endpoint")
assert(loads[nativeFile] == 1 and ADS_Cables.getNumCables() == 1, "updates do not duplicate hoses")

-- Sample the actual single-span Catmull-Rom uniforms consumed by the game
-- shader, rather than only inspecting the helper's intended control points.
local function sampleShader(id, t)
    local n, result = nodes[id], {}
    local p0, p1, p2, p3 = n.shader.cv0, n.shader.cv1, n.shader.cv3, n.shader.cv4
    assert(n.shader.cv2[1] == 0 and n.shader.cv2[2] == 0 and n.shader.cv2[3] == 0)
    for j = 1, 3 do
        result[j] = 0.5 * (2*p1[j] + (-p0[j]+p2[j])*t
            + (2*p0[j]-5*p1[j]+4*p2[j]-p3[j])*t*t
            + (-p0[j]+3*p1[j]-3*p2[j]+p3[j])*t*t*t)
    end
    if n.basis then
        local b, p = n.basis, result
        return {n.x+p[1]*b[1][1]+p[2]*b[2][1]+p[3]*b[3][1],
            n.y+p[1]*b[1][2]+p[2]*b[2][2]+p[3]*b[3][2],
            n.z+p[1]*b[1][3]+p[2]*b[2][3]+p[3]*b[3][3]}
    end
    result[1],result[2],result[3] = result[1]+n.x,result[2]+n.y,result[3]+n.z
    return result
end
local function direction(a, b)
    local dx, dy, dz = b[1]-a[1], b[2]-a[2], b[3]-a[3]
    local length = MathUtil.vector3Length(dx, dy, dz)
    assert(length > 1e-10, "curve must have no stationary pinch points")
    return {dx/length, dy/length, dz/length}
end
local function dot(a, b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function checkCurve(floor)
    for i, id in ipairs(hose.nodes) do
        local a, b = sampleShader(id, 0), sampleShader(id, 1)
        if i < #hose.nodes then
            local nextId = hose.nodes[i+1]
            local nextA = sampleShader(nextId, 0)
            for j = 1, 3 do assert(math.abs(b[j]-nextA[j]) < 1e-8, "mesh ends meet exactly") end
            local before = direction(sampleShader(id, 0.99999), b)
            local after = direction(nextA, sampleShader(nextId, 0.00001))
            assert(dot(before, after) > 0.9999, "no elbow at a mesh joint")
        end
        local previous, previousDirection = a, nil
        for step = 1, 100 do
            local p = sampleShader(id, step/100)
            local d = direction(previous, p)
            assert(math.abs(dot(d, nodes[id].basis[3])) < 0.9999,
                "shader tangent must stay away from its singular axis")
            if previousDirection then assert(dot(d, previousDirection) > 0.9,
                string.format("no sharp fold inside the curve (span %d step %d dot %.3f, separation %.2f)",
                    i, step, dot(d, previousDirection), hose.bx-hose.ax)) end
            if floor then assert(p[2] >= floor, "hose stays above the ground") end
            previous, previousDirection = p, d
        end
    end
    local start = direction(sampleShader(hose.nodes[1], 0), sampleShader(hose.nodes[1], 0.01))
    local finish = direction(sampleShader(hose.nodes[6], 0.99), sampleShader(hose.nodes[6], 1))
    assert(dot(start, nodes[pump].direction) > 0.9999, "straight exit from the pump")
    local out = nodes[inlet].direction
    assert(dot(finish, {-out[1],-out[2],-out[3]}) > 0.999, "straight entry into the animated gun")
end
checkCurve(0.12)
local paidOut = hose.length
setTranslation(inlet, 1.2, 1, -0.5)
update(localTool)
assert(hose.length < paidOut, "approaching the dispenser retracts the hose")
for _, distance in ipairs({0.4, 1, 3, 6}) do
    for _, sign in ipairs({-1, 1}) do
        setTranslation(pump, 0, 0.6, 0)
        setTranslation(inlet, distance, 1, 0)
        nodes[pump].direction = {sign, 0, 0}
        update(localTool)
        checkCurve(0.12)
        assert(hose.length < distance + 1.5, "no accumulated slack or long ground loops")
    end
end
-- Walk around the trolley while pointing the gun away from it as well.
for step = 0, 7 do
    local angle = step * math.pi / 4
    local dx, dz = math.cos(angle), math.sin(angle)
    for _, distance in ipairs({0.4, 1, 3, 6}) do
        setTranslation(pump, 0, 0.6, 0)
        setTranslation(inlet, dx * distance, 1, dz * distance)
        nodes[pump].direction = {1,0,0}
        nodes[inlet].direction = {dx * 0.7267,-0.6855,dz * 0.7267}
        update(localTool)
        checkCurve(0.12)
    end
end
-- Floor changes reduce sag as a whole instead of making angular contact points.
setTranslation(pump, 0, 0.8, 0)
setTranslation(inlet, 3, 0.8, 0)
nodes[pump].direction, nodes[inlet].direction = {1, 0, 0}, {-1, 0, 0}
terrainHeight = 0.65
ADS_Cables.update(ADS_Config.CABLES.FLOOR_PROBE_INTERVAL)
checkCurve(terrainHeight + 0.12)
local probes = raycasts
ADS_Cables.update(1)
assert(raycasts == probes, "floor raycasts remain on the existing timer")
terrainHeight = 0

setTranslation(inlet, 0, 0.8, 0)
update(localTool)
assert(hose.length == 0 and nodes[hose.nodes[1]].visible == false, "coincident ends do not reach the shader")
setTranslation(inlet, 2, 1, 0)
update(localTool)
assert(nodes[hose.nodes[1]].visible == true, "hose reappears when the ends separate")

-- Existing prototypes coexist with hoses and keep their separate asset.
local prototype = ADS_Cables.createCable({kind = ADS_Cables.KIND.COIL, length = 1.5,
    getStart = function() return 0, 1, 0 end, getEnd = function() return 1, 1, 1 end})
assert(prototype and ADS_Cables.getNumCables() == 2)
local rope = ADS_Cables.createCable({kind = ADS_Cables.KIND.ROPE, length = 3,
    getStart = function() return 0, 1, 0 end, getEnd = function() return 2, 1, 1 end})
assert(rope and nodes[rope.nodes[1]].name == "cableStraight", "original rope mesh retained")
ADS_Cables.update(16)
ADS_Cables.deleteCable(rope)
local remote = tool(true, {})
M.onHeldStart(remote)
update(remote)
assert(remote[specName].hose and remote.activeCalls > 0, "remote idle gun keeps its visual active")
assert(loads[nativeFile] == 1, "multiple players share the native template")
localTool.held = false
M.onHeldEnd(localTool)
assert(localTool[specName].hose == nil and ADS_Cables.getNumCables() == 2)
M.onDelete(remote)
ADS_Cables.deleteCable(prototype)
assert(ADS_Cables.getNumCables() == 0)
for request in pairs(releases) do assert(releases[request] == 1) end

-- A holder can arrive after the held event (client replication/loading).
local delayed = tool(true, {})
delayed.trolley = nil
M.onHeldStart(delayed)
update(delayed)
assert(delayed[specName].hose == nil)
delayed.trolley = trolley
update(delayed)
assert(delayed[specName].hose ~= nil)
trolley.isDeleted = true
ADS_Cables.update(16)
assert(ADS_Cables.getNumCables() == 0, "deleting a trolley removes the live hose")
M.onDelete(delayed)
trolley.isDeleted = false

local dedicated = tool(false)
M.onHeldStart(dedicated)
update(dedicated)
assert(dedicated[specName].hoseEndNode == nil and ADS_Cables.getNumCables() == 0,
    "dedicated servers create no visual resources")

-- Failed loads are bounded, but taking the gun again permits a fresh attempt.
failLoad = true
local failed = tool(true, {})
M.onHeldStart(failed)
update(failed)
local attempts = loads[nativeFile]
for i = 1, 10 do update(failed) end
assert(loads[nativeFile] == attempts and ADS_Cables.getNumCables() == 0)
failed.held = false
M.onHeldEnd(failed)
failed.held = true
failLoad = false
M.onHeldStart(failed)
update(failed)
assert(failed[specName].hose ~= nil, "a new pickup can recover from a failed load")
M.onDelete(failed)

-- The drain cart shares the gun model but has its own hose and pump controls.
dofile("scripts/items/ADS_PushCart.lua")
ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED = false
local stowedHose = node("parkedHose", nil, 0.12, 0.43, -0.28)
local stowedHoseUpper = node("parkedHoseUpper")
local drainCart = {["spec_ADS.adsPushCart"] = {
    gunHoseStart = pump, gunStowedHose = stowedHose, gunStowedHoseUpper = stowedHoseUpper
}}
local drainGun = tool(true, g_localPlayer)
drainGun.spec_tethered = {attachedHolder = {parent = drainCart}}
local function nativeSetHolder(_, holder)
    return holder
end
g_localPlayer.getHeldHandTool = function() return nil end
assert(M.setHolder(drainGun, nativeSetHolder, g_localPlayer) == g_localPlayer, "the drain gun can be equipped")
assert(M.setHolder(drainGun, nativeSetHolder, {}) == nil, "the drain gun cannot be stored in another holder")
assert(M.setHolder(drainGun, nativeSetHolder, drainGun.spec_tethered.attachedHolder) == drainGun.spec_tethered.attachedHolder,
    "the drain gun can be docked by the native holder")
assert(M.setHolder(localTool, nativeSetHolder, g_localPlayer) == g_localPlayer, "the dispenser gun still goes into the hands")
ADS_OilBarrels.updateGunPourClient = function() error("drain gun entered the dispenser pour flow") end
ADS_OilBarrels.requestGunPourStop = function() error("drain gun sent a dispenser request") end
local pumpPressed, pumpReleased = false, false
ADS_OilDrainCart = {
    getWasteFluid = function() return 0, 0, 65 end,
    updatePumpClient = function() end,
    requestPumpStart = function() pumpPressed = true end,
    requestPumpStop = function() pumpReleased = true end,
}
InputAction = {ACTIVATE_HANDTOOL = 1}
drainGun.getIsActiveForInput = function() return true end
drainGun.addActionEvent = function(self, action, target, callback, up, down)
    assert(action == InputAction.ACTIVATE_HANDTOOL and up and down)
    callback(target, action, 1)
    callback(target, action, 0)
end
M.onRegisterActionEvents(drainGun)
assert(pumpPressed and pumpReleased, "primary input starts and stops the waste pump")
M.onHeldStart(drainGun)
update(drainGun)
assert(drainGun[specName].hose ~= nil and nodes[stowedHose].visible == false and nodes[stowedHoseUpper].visible == false,
    "taking the drain gun swaps its parked mesh for a live hose")
drainGun.held = false
M.onHeldEnd(drainGun)
assert(drainGun[specName].hose == nil and nodes[stowedHose].visible == true and nodes[stowedHoseUpper].visible == true,
    "returning the drain gun restores its parked hose")
M.onDelete(drainGun)

-- The station switches the individual parked hose on holder transfer.
local station = {}
local stationGun = tool(true, g_localPlayer)
stationGun.trolley = nil
stationGun.held = false
stationGun.getCarryingPlayer = function(self) return self.carrier end
local dock = {parent = station, getHandTool = function(self) return self.stored end}
stationGun.spec_tethered = {attachedHolder = dock}
local parked = node("stationParkedHose")
local reelOutlet = node("guideRollerOutlet", nil, -0.529, 0.727, 0.821)
ADS_FieldServiceSkid = {getToolSupply = function(gun)
    if gun == stationGun then return station, reelOutlet, 1, false, parked end
end}
ADS_OilBarrels.updateGunPourClient = function() end
ADS_OilBarrels.requestGunPourStop = function() end
ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED = true
local function transferStationGun(self, target)
    self.carrier = target ~= dock and target or nil
    self.held = target ~= dock
    dock.stored = target == dock and self or nil
end
M.setHolder(stationGun, transferStationGun, dock)
update(stationGun)
assert(nodes[parked].visible and stationGun[specName].hose == nil, "only the baked tail is visible when docked")
M.setHolder(stationGun, transferStationGun, g_localPlayer)
assert(not nodes[parked].visible, "taking the gun hides the parked tail before its live hose is created")
M.onHeldStart(stationGun)
update(stationGun)
local liveHose = stationGun[specName].hose
assert(liveHose ~= nil and math.abs(liveHose.radius - 0.0065) < 1e-5, "the hose fits between the guide rollers")
local outletSpan = liveHose.spans[1]
assert(outletSpan.ay == outletSpan.by and outletSpan.ax == outletSpan.bx and outletSpan.bz > 1.07,
    "the hose runs horizontally past the drip pan before it bends")
M.setHolder(stationGun, transferStationGun, dock)
M.onHeldEnd(stationGun)
assert(nodes[parked].visible and stationGun[specName].hose == nil, "docking restores the baked tail")
M.onDelete(stationGun)
ADS_FieldServiceSkid = nil

-- Both specializations share local dock sounds, even if the native transfer
-- clears the carrier before it calls the holder's storage callback.
local sounds = {}
ADS_Audio = {play2D = function(id) sounds[#sounds + 1] = id end}
local function checkDockSounds(setHolder, parent, toolSpec)
    local dock = {parent = parent, getHandTool = function(self) return self.stored end}
    local handTool = {
        isClient = true, spec_tethered = {attachedHolder = dock}, ["spec_ADS.adsHandTools"] = toolSpec,
        getCarryingPlayer = function(self) return self.carrier end
    }
    local remote = {getHeldHandTool = function() return nil end}
    local function transfer(self, target)
        if target ~= dock and target ~= g_localPlayer and target ~= remote then return false end
        self.carrier = target ~= dock and target or nil
        dock.stored = target == dock and self or nil
        return true
    end

    local before = #sounds
    assert(setHolder(handTool, transfer, dock), "initial storage")
    assert(setHolder(handTool, transfer, remote), "another player takes the tool")
    assert(setHolder(handTool, transfer, dock), "another player returns the tool")
    assert(#sounds == before)
    assert(setHolder(handTool, transfer, g_localPlayer), "local pickup")
    assert(#sounds == before + 1 and sounds[#sounds] == "ui.toolCase.take")
    setHolder(handTool, transfer, {})
    assert(#sounds == before + 1, "rejected transfer is silent")
    assert(setHolder(handTool, transfer, dock), "local return")
    assert(setHolder(handTool, transfer, dock), "repeated dock update")
    assert(#sounds == before + 2 and sounds[#sounds] == "ui.toolCase.return")
end

checkDockSounds(M.setHolder, drainCart)
checkDockSounds(M.setHolder, {})
checkDockSounds(adsHandTools.setHolder, {}, {toolKind = "airBlower"})
checkDockSounds(adsHandTools.setHolder, {}, {toolKind = "jumperCables", isMobileChargerCables = true})

ADS_Cables.deleteAll()
assert(ADS_Cables.getNumCables() == 0)
print("ADS_OilGunHoseTest: PASS")
