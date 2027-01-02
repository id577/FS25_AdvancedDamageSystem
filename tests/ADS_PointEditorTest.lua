local root = "gui/dialogs/pointEditor/"
dofile(root .. "ADS_PointEditorScene.lua")

local sceneApi = ADS_PointEditorScene
math.clamp = math.clamp or function(value, min, max) return math.max(min, math.min(value, max)) end
local fov = math.tan(math.rad(21))
local coordinates = {
    [1] = {0, 0, 0}, -- Root frame
    [2] = {0, 0, 5}, -- Camera looking down -Z
    [3] = {1, 0, 0} -- Component with local X pointing along world Y
}

function localDirectionToWorld(node, x, y, z)
    if node == 3 then return -y, 2 * x, z end
    return x, y, z
end

function getWorldTranslation(node)
    return unpack(coordinates[node])
end

function localToWorld(node, x, y, z)
    local ox, oy, oz = getWorldTranslation(node)
    local dx, dy, dz = localDirectionToWorld(node, x, y, z)
    return ox + dx, oy + dy, oz + dz
end

local function approx(actual, expected)
    assert(math.abs(actual - expected) < 1e-8, string.format("expected %.8f, got %.8f", expected, actual))
end

local scene = {camera = 2, aspect = 1.6, viewX = 0, viewY = 0, viewW = 1, viewH = 1}
local point = {node = 1, xyz = {-0.2, 0.6, 0}}
local u = 0.5 + point.xyz[1] / (10 * fov * scene.aspect)
local v = 0.5 + point.xyz[2] / (10 * fov)
local drag = assert(sceneApi.beginDrag(scene, point, 1, u, v))
sceneApi.drag(scene, drag, u + 0.9 / (10 * fov * scene.aspect), v)
approx(point.xyz[1], 0.7)
approx(point.xyz[2], 0.6)
approx(point.xyz[3], 0)
sceneApi.drag(scene, drag, u, v)
approx(point.xyz[1], -0.2)

point = {node = 3, xyz = {0, 0, 0}}
u = 0.5 + 1 / (10 * fov * scene.aspect)
drag = assert(sceneApi.beginDrag(scene, point, 1, u, 0.5))
sceneApi.drag(scene, drag, u, 0.5 + 1.2 / (10 * fov))
approx(point.xyz[1], 0.6)
approx(point.xyz[2], 0)
approx(point.xyz[3], 0)

point = {node = 1, xyz = {0, 0, 0}}
assert(sceneApi.beginDrag(scene, point, 3, 0.5, 0.5) == nil)

-- Projecting and dragging use the same screen coordinates when the model pane
-- occupies an off-center portion of the active game camera.
function worldToLocal(node, x, y, z)
    local ox, oy, oz = getWorldTranslation(node)
    return x - ox, y - oy, z - oz
end
function projectToCamera(node, aspect, x, y, z)
    local lx, ly, lz = worldToLocal(node, x, y, z)
    return 0.5 + lx / (-2 * lz * fov * aspect), 0.5 + ly / (-2 * lz * fov)
end
local inset = {camera = 2, aspect = 1.6, viewX = 0.02, viewY = 0.1, viewW = 0.72, viewH = 0.8}
u, v = sceneApi.project(inset, 0, 0, 0)
approx(inset.viewX + u * inset.viewW, 0.5)
approx(inset.viewY + v * inset.viewH, 0.5)
drag = assert(sceneApi.beginDrag(inset, point, 1, u, v))
sceneApi.drag(inset, drag, u + 0.5 / (10 * fov * inset.aspect * inset.viewW), v)
approx(point.xyz[1], 0.5)

-- A shop preview retains the loaded component trees and is owned by one screen.
g_currentMission = {}
VehiclePropertyState = {SHOP_CONFIG = 1}
VehicleLoadingState = {OK = 1}
LightType = {SPOT = 1}
local storeItem = {}
g_storeManager = {getItemByXMLFilename = function(_, filename)
    assert(filename == "tractor.xml")
    return storeItem
end}
local loadRequest
VehicleLoadingData = {new = function()
    return setmetatable({}, {__index = function(_, method)
        if method == "load" then
            return function(self, callback, target, args)
                loadRequest = {data = self, finish = function(vehicles)
                    callback(target, vehicles, VehicleLoadingState.OK, args)
                end}
            end
        end
        return function(self, ...) self[method] = {...} end
    end})
end}
local linked, deleted = {}, {}
local releasedShowroom
g_i3DManager = {
    loadSharedI3DFile = function(_, filename, callOnCreate, withPhysics)
        assert(filename == "data/store/ui/shop.i3d" and not callOnCreate and not withPhysics)
        return 22, 23
    end,
    releaseSharedI3DFile = function(_, request) releasedShowroom = request end
}
g_pixelSizeX, g_pixelSizeY = 1 / 1920, 1 / 1080
g_cameraManager = {
    active = 9,
    getActiveCamera = function(self) return self.active end,
    addCamera = function(self, camera) self.added = camera end,
    setActiveCamera = function(self, camera) self.active = camera end,
    removeCamera = function(self, camera) self.removed = camera end
}
function getRootNode() return 100 end
function createTransformGroup() return 20 end
function createCamera() return 21 end
function createLightSource() return 0 end
function link(parent, child) linked[child] = parent end
function setVisibility() end
function setRotation() end
function setDirection() end
function setTranslation(node, x, y, z) coordinates[node] = {x, y, z} end
function entityExists(node) return coordinates[node] ~= nil end
function delete(node) deleted[#deleted + 1] = node end
function getParent(node)
    if node == 4 then return 100 end
    error("unexpected node " .. tostring(node))
end
function localToLocal(node, parent, x, y, z)
    local wx, wy, wz = localToWorld(node, x, y, z)
    local px, py, pz = getWorldTranslation(parent)
    return wx - px, wy - py, wz - pz
end
function localRotationToLocal() return 0, 0, 0 end

local source = {configFileName = "tractor.xml", rootNode = 1,
    components = {{node = 1}, {node = 3}}, configurations = {wheel = 2}}
local preview = {rootNode = 11, components = {{node = 11}, {node = 13}},
    size = {widthOffset = 0.1, lengthOffset = -2.259},
    removeFromPhysics = function(self) self.physicsRemoved = true end,
    setVisibility = function(self, visible) self.visible = visible end,
    delete = function(self, immediate)
        assert(immediate)
        self.isDeleted = true
        deleted[#deleted + 1] = self.rootNode
    end
}
coordinates[11], coordinates[13] = {0, -100, 0}, {1, -100, 0}
local edits = {{sourceNode = 3, original = {0.25, 0, 1}}}
local previewScene = assert(sceneApi.open(source, edits))
assert(previewScene.loading and previewScene.camera == nil)
assert(loadRequest.data.setStoreItem[1] == storeItem)
assert(loadRequest.data.setConfigurations[1] == source.configurations)
assert(loadRequest.data.setPropertyState[1] == VehiclePropertyState.SHOP_CONFIG)
assert(loadRequest.data.setIsRegistered[1] == false and loadRequest.data.setIsSaved[1] == false)
assert(loadRequest.data.setAddToPhysics[1] == false)
loadRequest.finish({preview})
assert(previewScene.target[1] == 0.1 and previewScene.target[3] == -2.259)
assert(not previewScene.loading and previewScene.preview == preview and previewScene.camera == 21)
assert(preview.physicsRemoved and preview.visible and linked[11] == 20 and linked[13] == 20)
assert(linked[22] == 20 and coordinates[20][2] == -100)
assert(edits[1].node == 13 and edits[1].xyz[1] == 0.25)
local restored = {{sourceNode = 3, original = {0.5, 0, 1}}}
sceneApi.bindPoints(previewScene, source, restored)
assert(restored[1].node == 13 and restored[1].xyz[1] == 0.5 and previewScene.preview == preview)
coordinates[4] = {0.5, 0.1, 0.2}
local unmatched = {sourceNode = 4, original = {0.25, 0, 1}, saveAnchor = "4"}
sceneApi.bindPoints(previewScene, source, {unmatched})
assert(unmatched.node == 11 and unmatched.saveTransform ~= nil and unmatched.saveAnchor == "4",
    "a missing preview node should use the preview root while keeping its source anchor for saving")
local unmatchedX, unmatchedY, unmatchedZ = sceneApi.worldPosition(unmatched)
local previewX, previewY, previewZ = getWorldTranslation(preview.rootNode)
approx(unmatchedX, previewX + 0.75)
approx(unmatchedY, previewY + 0.1)
approx(unmatchedZ, previewZ + 1.2)
coordinates[4][1] = 4
unmatched.xyz[1] = unmatched.xyz[1] + 0.1
local savedX, savedY, savedZ = sceneApi.getSavePosition(unmatched)
approx(savedX, 0.35)
approx(savedY, 0)
approx(savedZ, 1)
assert(linked[1] == nil and linked[3] == nil)
sceneApi.setViewport(previewScene, {0.01, 0.1}, {0.72, 0.8})
assert(previewScene.active and g_cameraManager.added == 21 and g_cameraManager.active == 21)
assert(previewScene.previousCamera == 9)
sceneApi.close(previewScene)
assert(deleted[1] == 11 and deleted[2] == 20, "vehicle should be freed before its preview root")
assert(g_cameraManager.active == 9 and g_cameraManager.removed == 21 and releasedShowroom == 23)

local pendingScene = sceneApi.open(source, {})
sceneApi.close(pendingScene)
local latePreview = {rootNode = 31, delete = preview.delete}
loadRequest.finish({latePreview})
assert(latePreview.isDeleted and pendingScene.root == nil)

-- Exercise the editor against offsets shared with the source vehicle/catalog.
-- The GUI and renderer are mocked, while draft and filter behavior is real.
ScreenElement = {
    new = function(_, mt) return setmetatable({}, mt) end,
    onOpen = function() end,
    onClose = function() end,
    update = function() end,
    draw = function() end
}
function Class(class, base)
    function class.superClass() return base end
    return {__index = setmetatable(class, {__index = base})}
end
g_currentModDirectory = ""
dofile("scripts/ADS_Config.lua")
g_i18n = {getText = function(_, key) return key end}

local rendered = {}
g_screenAspectRatio = g_pixelSizeY / g_pixelSizeX
GuiUtils = {getUVs = function(bounds) return bounds end}
Overlay = {new = function(path)
    return {
        setUVs = function(self, uv) self.uv = uv end,
        setPosition = function() end,
        setDimension = function() end,
        setColor = function(self, ...) self.color = {...} end,
        render = function(self, ...) rendered[#rendered + 1] = {
            path = path, uv = self.uv, color = self.color, clip = {...}
        } end
    }
end}
drawFilledRect = function() end
dofile("gui/hud/ADS_ServicePointHud.lua")

local catalogOffset = {0.25, 0, 1.5, node = 3}
ADS_Consumables = {FIELD_FILTER_KEYS = {}, getConsumableNameKey = function(_, _, key) return key end}
ADS_FieldServiceSkid = {getDieselTank = function() end}
ADS_Maintenance = {getInspectionZones = function() return {} end}
ADS_ServicePoints = {DRAIN_KEYS = {"motorOil"}, INSPECTION_POINT_KEYS = {}, BLOW_OUT_ZONE_KEYS = {}}
dofile("scripts/core/ADS_ServicePointOverrides.lua")
local overrides = ADS_ServicePointOverrides
local authored, blocked = {}, false
local admin = true
overrides.isLocalAdmin = function() return admin end
overrides.canSave = function() return true end
overrides.getEditVersion = function() return "tractor", 0 end
overrides.getAnchor = function(_, node) return tostring(node) end
overrides.canExport = function(target) return target ~= nil and next(authored) ~= nil end
local exportMessage, exportVehicle, exports
exports = 0
overrides.export = function(vehicle)
    exportVehicle = vehicle
    exports = exports + 1
    return "profile/exports/servicePointsExport.xml"
end
InfoDialog = {show = function(message) exportMessage = message end}
local confirmRestore
local confirmDiscard
YesNoDialog = {show = function(callback, _, warning)
    if warning == "ads_pointEditor_discardConfirm" then
        confirmDiscard = callback
        return
    end
    assert(warning == "ads_pointEditor_restoreConfirm")
    confirmRestore = callback
end}
overrides.save = function(_, changes)
    if changes == nil then
        authored = {}
    else
        for id, value in pairs(changes) do authored[id] = value or nil end
    end
    return true
end
local function fluidOffset(role, defaultsOnly)
    local saved = not defaultsOnly and authored[overrides.pointId("fluid", "motorOil", role)] or nil
    return saved ~= nil and {saved[1], saved[2], saved[3], node = 3} or catalogOffset
end
ADS_ServicePoints.getInspectionFluidOffset = function(_, _, forInspection, defaultsOnly)
    return fluidOffset(forInspection and "check" or "fill", defaultsOnly)
end
ADS_ServicePoints.getFluidAccessOffset = function(_, _, defaultsOnly) return fluidOffset("opening", defaultsOnly) end
local invalidated = 0
ADS_ServicePoints.resetGeometryCache = function() invalidated = invalidated + 1 end
local asyncRequest
overrides.requestChange = function(vehicle, key, revision, changes, requestId)
    if asyncRequest ~= nil then
        asyncRequest = {id = requestId, changes = changes}
        return nil
    end
    if (changes ~= nil or next(authored) ~= nil) and blocked then return overrides.RESULT.BUSY end
    if changes ~= nil or next(authored) ~= nil then
        overrides.save(vehicle, changes)
        ADS_ServicePoints.resetGeometryCache(vehicle)
    end
    return overrides.RESULT.OK, revision + 1
end
ADS_Main = {vehicles = {}}
ADS_FieldDrain = {isActive = function() return blocked end}
ADS_FieldFilters = {isActive = function() return false end}
ADS_VehicleProfile = {hasEngineBlockHeater = function(vehicle) return vehicle.hasHeater == true end}
local inspectionMarker = {0, 0, 0}
local drainOutlet = {0.6, 0.2, 0.5}
local airOutlet = {0, 1, 0}
-- The game-facing getters can return a second position for the reach check.
ADS_ServicePoints.getInspectionOffset = function() return inspectionMarker, inspectionMarker end
ADS_ServicePoints.getAirSupplyOffset = function() return airOutlet, airOutlet end
ADS_ServicePoints.getVisualFindings = function() return {} end
ADS_ServicePoints.getDrainOutletOffset = function() return drainOutlet end
ADS_ServicePoints.getDrainInteractionOffset = function() return drainOutlet, drainOutlet end
ADS_ServicePoints.getDrainOffset = function() return drainOutlet end
ADS_ServicePoints.getBlowOutZones = function() end

function getName(node) return tostring(node) end
local function control()
    return {
        size = {0.2, 0.08}, position = {0, 0},
        setDisabled = function(self, disabled) self.disabled = disabled end,
        setVisible = function(self, visible) self.visible = visible end,
        setSelected = function(self, selected) self.selected = selected end,
        setPosition = function(self, x, y) self.position = {x, y} end,
        setSize = function(self, x, y) self.size = {x or self.size[1], y or self.size[2]} end,
        setText = function(self, text) self.text = text end,
        setImageFilename = function(self, filename, icon) self.filename, self.icon = filename, icon end,
        setImageColor = function(self, _, r, g, b, a) self.color = {r, g, b, a} end,
        getText = function(self) return self.text end
    }
end

local closed = false
sceneApi.setViewport = function() end
sceneApi.bindPoints = function(_, _, points)
    for _, entry in ipairs(points) do
        entry.node = entry.sourceNode
        entry.xyz = {unpack(entry.original)}
    end
end
sceneApi.open = function(target, points)
    sceneApi.bindPoints(scene, target, points)
    return scene
end
sceneApi.close = function(value)
    assert(value == scene)
    closed = true
end

dofile(root .. "ADS_PointEditor.lua")
local screenName = "ADS_PointEditor"
g_gui = {
    guis = {},
    getIsGuiVisible = function(self) return self.currentGuiName ~= nil end,
    loadGui = function(self, path, name, editor)
        assert(path == root .. "ADS_PointEditor.xml" and name == screenName)
        -- FS25 attaches all XML controls by ID before opening the screen.
        local xml = assert(io.open(path, "r"))
        local layout = xml:read("*a")
        for id in layout:gmatch(' id="([^"]+)"') do
            editor[id] = control()
        end
        xml:close()
        editor.editorRoot.absPosition = {0.015, 0}
        editor.editorRoot.absSize = {0.97, 1}
        editor.filters.size[2] = 0.18
        editor.details.size[2] = 0.17
        local coordinateProfile = assert(layout:match('<Profile name="adsPeCoordinate"[^>]*>(.-)</Profile>'))
        local surfaceProfile = assert(layout:match('<Profile name="adsPeSurface"[^>]*>(.-)</Profile>'))
        assert(coordinateProfile:match('<maxInputTextWidth value="%d+px"'))
        assert(surfaceProfile:match('<imageSliceId value="gui%.colorPreset"'))
        assert(coordinateProfile:match('<cursorSliceId value="gui%.colorPreset"'))
        assert(editor.pointList ~= nil)
        editor.pointList.setDataSource = function() end
        editor.pointList.setDelegate = function() end
        editor.pointList.setSelectedItem = function() end
        editor.pointList.reloadData = function() end
        self.guis[name] = editor
        return editor
    end,
    showGui = function(self, name)
        local previous = self.guis[self.currentGuiName]
        if previous ~= nil then previous:onClose() end
        self.currentGuiName = name
        local screen = self.guis[name]
        if screen ~= nil then screen:onOpen() end
        return screen
    end
}
local vehicle = {rootNode = 1, spec_AdvancedDamageSystem = {}, getFullName = function() return "Tractor" end}
ADS_Main.vehicles.tractor = vehicle
admin = false
assert(not ADS_PointEditor.open(vehicle))
admin = true
assert(ADS_PointEditor.open(vehicle))
local editor = assert(g_gui.guis[screenName])
assert(editor.header == nil and editor.modelText == nil)
assert(editor.restoreDefault.icon == "images/icons/workshop/vehicle_setup_undo.dds")
assert(editor.exportPoints.icon == "images/icons/workshop/workshop_export.dds")
approx(editor.footer.size[1], editor.editorRoot.absSize[1])
approx(editor.viewport.position[2], editor.footer.size[2])
approx(editor.viewport.position[2] + editor.viewport.size[2], editor.editorRoot.absSize[2])
approx(editor.editorRoot.absPosition[1] + editor.viewport.position[1], 0)
approx(editor.viewport.position[1] + editor.viewport.size[1], editor.sidebar.position[1])
approx(editor.editorRoot.absPosition[1] + editor.sidebar.position[1] + editor.sidebar.size[1], 1)
-- The list fills the panel between the filters and the details.
local panelTop = editor.pointsPanel.position[2] + editor.pointsPanel.size[2]
assert(editor.pointsPanel.position[2] > editor.details.position[2] + editor.details.size[2])
assert(panelTop < editor.filters.position[2])
approx(editor.pointList.size[2] + editor.pixelUnitY * 10, editor.pointsTitle.position[2])
approx(editor.pointSliderBox.size[2], editor.pointList.size[2])
assert(editor.filter1.text == "ads_pointEditor_fluids" and editor.filterSurface1.selected)
assert(#editor.visiblePoints == 4, "expected inspection, shared check/fill, drain and air outlet")
assert(editor.visiblePoints[1].label == "ads_pointEditor_mainInteractionPoint")
assert(editor.visiblePoints[4].label == "ads_air_supply_point")
assert(not editor.filter8.visible, "no electrical filter without a heater")
scene.active = true
editor.viewport.absPosition, editor.viewport.absSize = {0.01, 0.1}, {0.72, 0.8}
scene.width, scene.heightPixels = 0.72 / g_pixelSizeX, 0.8 / g_pixelSizeY
editor:draw()
assert(#rendered == 12, "each point should draw the HUD fill, outline and icon")
assert(rendered[1].path == "images/textures/ui/servicePointMarker.dds" and rendered[1].uv[1] == 0)
assert(rendered[2].path == rendered[1].path and rendered[2].uv[1] == 256)
assert(rendered[3].path == "images/icons/vehicles/tractor_medium.dds")
assert(rendered[6].path == "images/icons/service/consumables/motorOil.dds")
assert(rendered[9].path == rendered[6].path, "fill and drain use the same fluid symbol")
assert(rendered[12].path == "images/icons/service/radial/airBlower.dds")
approx(rendered[5].color[1], 0.32)
approx(rendered[5].color[2], 0.74)
approx(rendered[5].color[3], 1)
approx(rendered[8].color[1], 1)
approx(rendered[8].color[2], 0.69)
approx(rendered[8].color[3], 0.26)
approx(rendered[5].clip[3], 0.73)
assert(editor.markers[2].radius > 0)

-- Filter tags and recycled list rows match the existing 3D marker colors.
local cell = {label = control(), pointIcon = control(), getAttribute = function(self, name) return self[name] end}
for _, sample in ipairs({{2, 1, 5, 6}, {3, 2, 8, 9}, {4, 6, 11, 12}}) do
    local row, filter, outline, symbol = unpack(sample)
    editor:populateCellForItemInSection(nil, 1, row, cell)
    assert(cell.pointIcon.visible and cell.pointIcon.filename == rendered[symbol].path)
    for channel = 1, 4 do
        approx(cell.pointIcon.color[channel], rendered[outline].color[channel])
        approx(editor["filterMark" .. filter].color[channel], cell.pointIcon.color[channel])
    end
end
editor:populateCellForItemInSection(nil, 1, 5, cell)
assert(not cell.pointIcon.visible and cell.label.text == "")

editor:selectPoint(2)
local draft = editor.selected
assert(draft.node == 3)
editor.coordX:setText("-1,25")
editor:onCoordEnter(editor.coordX)
approx(draft.xyz[1], -1.25)
approx(catalogOffset[1], 0.25)
editor.coordX:setText("1,2.3")
editor:onCoordEnter(editor.coordX)
approx(draft.xyz[1], -1.25)
assert(editor.statusText.text == "ads_pointEditor_invalid")

editor:onFilterClick(editor.filter1)
assert(editor.selected == nil and #editor.visiblePoints == 3)
assert(not editor.filterSurface1.selected)
approx(editor.filterMark1.color[1], rendered[5].color[1])
editor:onFilterClick(editor.filter1)
editor:selectPoint(2)
assert(editor.selected == draft)
approx(draft.xyz[1], -1.25)
editor.drag = {point = draft, axis = 1, original = -2}
editor:onClickBack()
approx(draft.xyz[1], -2)
editor:onResetPoint()
approx(draft.xyz[1], 0.25)
assert(editor.savePoints.disabled)
assert(editor.exportPoints.disabled)
editor:onExportPoints()
assert(exports == 0)

editor.coordX:setText("1.2")
editor:onCoordEnter(editor.coordX)
assert(not editor.savePoints.disabled)
blocked = true
editor:onSavePoints()
assert(next(authored) == nil and invalidated == 0)
assert(editor.statusText.text == "ads_pointEditor_saveBusy")
blocked = false
editor:onSavePoints()
assert(invalidated == 1 and editor.savePoints.disabled and not editor.restoreDefault.disabled)
assert(not editor.exportPoints.disabled)
editor:onExportPoints()
assert(exports == 1 and exportVehicle == vehicle and exportMessage == "ads_pointEditor_exportDone")
for _, role in ipairs({"check", "fill", "opening"}) do
    local record = assert(authored[overrides.pointId("fluid", "motorOil", role)])
    approx(record[1], 1.2)
    assert(record.anchor == "3")
end
ADS_PointEditor.close()
assert(ADS_PointEditor.open(vehicle))
editor:selectPoint(2)
approx(editor.selected.xyz[1], 1.2)
editor:onRestoreDefault()
confirmRestore(false)
approx(editor.selected.xyz[1], 1.2)
assert(next(authored) ~= nil and invalidated == 1, "cancelling the reset preserves saved points")
-- Reset is available with the saved points hidden and no selection.
editor:onFilterClick(editor.filter1)
assert(editor.selected == nil and not editor.restoreDefault.disabled)
authored["zone/temporarilyMissing/marker"] = {1, 2, 3, anchor = "root"}
editor:onRestoreDefault()
confirmRestore(true)
assert(next(authored) == nil and invalidated == 2 and editor.restoreDefault.disabled)
assert(editor.scene == scene and editor.statusText.text == "ads_pointEditor_defaultsRestored")
editor:onFilterClick(editor.filter1)
editor:selectPoint(2)
approx(editor.selected.xyz[1], 0.25)
editor.coordX:setText("1.2")
editor:onCoordEnter(editor.coordX)
assert(not editor.restoreDefault.disabled and not editor.savePoints.disabled)
editor:onRestoreDefault()
confirmRestore(true)
assert(editor.savePoints.disabled and invalidated == 2, "resetting a draft requires no saved-file write")
editor:selectPoint(2)
editor.coordX:setText("1.2")
editor:onCoordEnter(editor.coordX)
asyncRequest = {}
editor:onSavePoints()
assert(editor.pendingChange ~= nil and editor.savePoints.disabled and editor.coordX.disabled)
editor:onClickBack()
assert(editor.scene == scene and editor.pendingChange and editor.pendingChange.id == asyncRequest.id,
    "Back must not discard a save before the server replies")
assert(editor.backButton.disabled and confirmDiscard == nil and editor.statusText.text == "ads_pointEditor_savePending")
ADS_PointEditor.onChangeResult(asyncRequest.id + 1, overrides.RESULT.OK, 42)
assert(editor.pendingChange ~= nil and editor.revision ~= 42)
ADS_PointEditor.onChangeResult(asyncRequest.id, overrides.RESULT.STALE)
assert(editor.pendingChange == nil and not editor.savePoints.disabled and not editor.backButton.disabled)
approx(editor.selected.xyz[1], 1.2)
approx(editor.selected.original[1], 0.25)
assert(editor.statusText.text == "ads_pointEditor_saveStale")
editor:onClickBack()
assert(confirmDiscard and editor.scene == scene, "a rejected save is still an unsaved draft")
confirmDiscard(false)
confirmDiscard = nil

-- A value typed without Enter is saved, whether the field is still active or lost its focus.
local escape = false
Input = Input or {}
Input.KEY_esc = Input.KEY_esc or 27
Input.isKeyPressed = function(key) return key == Input.KEY_esc and escape end
for _, input in ipairs(editor.coords) do
    input.setForcePressed = function(self, pressed) self.forcePressed = pressed end
end
asyncRequest = nil
local typed = editor.coordY
typed.forcePressed = true
typed:setText("0.75")
editor:trackTyping()
editor:onSavePoints()
approx(authored[overrides.pointId("fluid", "motorOil", "fill")][2], 0.75)
approx(editor.selected.xyz[2], 0.75)
assert(editor.selected.ids[1] == overrides.pointId("fluid", "motorOil", "check"), "a save keeps the selection")
typed.forcePressed = true
typed:setText("0.8")
editor:trackTyping()
typed.forcePressed = false
typed:setText("0.750") -- The element restored its old text when it lost the focus.
editor:trackTyping()
approx(editor.selected.xyz[2], 0.8)
typed.forcePressed = true
typed:setText("0.9")
editor:trackTyping()
escape = true
typed.forcePressed = false
editor:onCoordCancel(typed)
escape = false
editor:trackTyping()
approx(editor.selected.xyz[2], 0.8)
typed.forcePressed = true
typed:setText("abc")
editor:trackTyping()
local revisionBefore = editor.revision
editor:onSavePoints()
assert(editor.revision == revisionBefore and editor.statusText.text == "ads_pointEditor_invalid",
    "invalid text stops the save")
-- Leaving a field untouched does not round the stored coordinate.
editor.selected.xyz[1] = 1.23456
editor.coordX:setText("1.235")
editor:onCoordEnter(editor.coordX)
approx(editor.selected.xyz[1], 1.23456)

-- Unsaved edits are neither exported silently nor lost on leaving.
local exportsBefore = exports
editor:onExportPoints()
assert(exports == exportsBefore and exportMessage == "ads_pointEditor_exportUnsaved")
editor:onClickBack()
assert(editor.scene == scene and confirmDiscard ~= nil, "leaving asks about unsaved edits")
confirmDiscard(false)
assert(editor.scene == scene)
editor:onClickBack()
confirmDiscard(true)
assert(closed and editor.scene == nil and #editor.points == 0)
authored, confirmDiscard = {}, nil
assert(ADS_PointEditor.open(vehicle))
editor:onClickBack()
assert(confirmDiscard == nil and editor.scene == nil, "leaving without edits asks nothing")

-- A lost reply releases the editor without claiming success. A later reply
-- belongs only to its original request, even during a retry.
assert(ADS_PointEditor.open(vehicle))
editor:selectPoint(2)
editor.coordX:setText("1.2")
editor:onCoordEnter(editor.coordX)
asyncRequest = {}
editor:onSavePoints()
local expiredId, oldRevision = asyncRequest.id, editor.revision
editor:update(ADS_Config.SERVICE_POINTS.EDITOR_REQUEST_TIMEOUT_MS - 1)
assert(editor.backButton.disabled and editor.pendingChange.id == expiredId)
editor:update(1)
assert(editor.pendingChange == nil and not editor.backButton.disabled and not editor.savePoints.disabled)
assert(not editor.coordX.disabled and editor.statusText.text == "ads_pointEditor_saveTimeout")
approx(editor.selected.xyz[1], 1.2)
approx(editor.selected.original[1], 0.25)
editor:onClickBack()
assert(confirmDiscard and editor.scene == scene)
confirmDiscard(false)
confirmDiscard = nil
editor.coordX:setText("1.4")
editor:onCoordEnter(editor.coordX)
editor:onSavePoints()
assert(asyncRequest.id ~= expiredId)
ADS_PointEditor.onChangeResult(expiredId, overrides.RESULT.OK, 42)
assert(editor.pendingChange.id == asyncRequest.id and editor.revision == oldRevision and editor.backButton.disabled)
approx(editor.selected.xyz[1], 1.4)
overrides.save(vehicle, asyncRequest.changes)
ADS_PointEditor.onChangeResult(asyncRequest.id, overrides.RESULT.OK, oldRevision + 1)
assert(not editor.backButton.disabled and editor.savePoints.disabled and editor.revision == oldRevision + 1)
approx(editor.selected.original[1], 1.4)

-- Reset uses the same server round trip and must also protect a current draft.
editor.coordX:setText("1.6")
editor:onCoordEnter(editor.coordX)
editor:onRestoreDefault()
confirmRestore(true)
editor:onClickBack()
assert(editor.backButton.disabled and editor.pendingChange.reset and editor.scene == scene)
ADS_PointEditor.onChangeResult(asyncRequest.id, overrides.RESULT.BUSY)
assert(not editor.backButton.disabled and editor.statusText.text == "ads_pointEditor_saveBusy")
approx(editor.selected.xyz[1], 1.6)
editor:onRestoreDefault()
confirmRestore(true)
overrides.save(vehicle, nil)
ADS_PointEditor.onChangeResult(asyncRequest.id, overrides.RESULT.OK, oldRevision + 2)
assert(not editor.backButton.disabled and editor.statusText.text == "ads_pointEditor_defaultsRestored")
editor:onClickBack()
assert(editor.scene == nil and confirmDiscard == nil, "a confirmed reset leaves no pending draft")
asyncRequest = nil

-- Each formerly preview-only row must submit its local coordinates and anchor.
local service = ADS_ServicePoints
local authoredRows = {
    inspection = {0, 0, 0},
    chassisCheck = {0.1, 0.3, -0.5, node = 3},
    chassisReach = {0.2, 0.4, -0.6, node = 3},
    sharedGrease = {-0.3, 0, 0},
    looseGrease = {0.3, 0, 0},
    manual = {0.4, 0, 0},
    fuel = {0.5, 0, 0, node = 3},
    compressor = {0.6, 0, 0},
    heater = {0, 0.45, 0},
    radiatorFirst = {0.7, 0, 0},
    radiatorSecond = {0.8, 0, 0, node = 3},
    finding = {0.9, 0, 0, node = 3}
}
local function both(offset)
    return offset, offset
end
service.getInspectionOffset = function() return both(authoredRows.inspection) end
service.INSPECTION_POINT_KEYS = {"radiator", "chassisLubrication", "hitchLubrication"}
service.LUBRICATION_POINT_KEYS = {"chassisLubrication", "hitchLubrication", "implementBearingLubrication"}
service.isLubricationPointKey = function(key) return key == "chassisLubrication" or key == "hitchLubrication" end
service.getInspectionPointOffset = function(_, key, forInspection)
    if key == "chassisLubrication" then
        local marker = forInspection and authoredRows.chassisCheck or authoredRows.chassisReach
        return marker, authoredRows.chassisReach
    end
    if key == "hitchLubrication" then return both(authoredRows.sharedGrease) end
    assert(key == "radiator")
    return both(authoredRows.manual)
end
service.getLubricationPointOffset = function(_, key)
    if key == "chassisLubrication" then return both(authoredRows.chassisReach) end
    if key == "hitchLubrication" then return both(authoredRows.sharedGrease) end
    assert(key == "implementBearingLubrication")
    return both(authoredRows.looseGrease)
end
ADS_FieldServiceSkid.getDieselTank = function() return {}, 3 end
service.getFuelInteractionOffset = function(_, node)
    assert(node == 3)
    return both(authoredRows.fuel)
end
service.getAirSupplyOffset = function() return both(authoredRows.compressor) end
vehicle.hasHeater = true
service.getHeaterSocketOffset = function() return {0, 0.3, 0}, true end
ADS_PowerOutletView = {getSocketFace = function() return unpack(authoredRows.heater) end}
service.BLOW_OUT_ZONE_KEYS = {"radiator"}
service.getBlowOutZones = function()
    return {radiator = {
        {offset = authoredRows.radiatorFirst, radius = 0.5},
        {offset = authoredRows.radiatorSecond, radius = 0.75}
    }}
end
ADS_Components = {getComponentDefinition = function() return {name = "testFinding"} end}
service.getVisualFindings = function() return {{componentId = "testComponent"}} end
service.getFindingOffset = function(_, componentId)
    assert(componentId == "testComponent")
    return authoredRows.finding
end

local function editPoint(offset, value)
    for row, entry in ipairs(editor.visiblePoints) do
        if entry.original[1] == offset[1] and entry.original[2] == offset[2]
            and entry.original[3] == offset[3] and entry.node == (offset.node or vehicle.rootNode) then
            assert(entry.ids ~= nil and #entry.ids > 0, entry.label .. " needs a save ID")
            editor:selectPoint(row)
            assert(not editor.coordX.disabled, entry.label .. " needs an editable X coordinate")
            editor.coordX:setText(tostring(value))
            editor:onCoordEnter(editor.coordX)
            return entry
        end
    end
    error("missing editor row with X = " .. tostring(offset[1]))
end

local function assertSaved(entries)
    local seen = {}
    for entry, value in pairs(entries) do
        for _, id in ipairs(entry.ids) do
            assert(not seen[id], "a save ID is shared by distinct rows: " .. id)
            local record = assert(authored[id], "missing saved row: " .. entry.label)
            approx(record[1], value)
            approx(record[2], entry.xyz[2])
            approx(record[3], entry.xyz[3])
            assert(record.anchor == tostring(entry.node))
            seen[id] = true
        end
    end
    for id in pairs(authored) do
        assert(seen[id], "an unedited row was saved: " .. id)
    end
end

asyncRequest = nil
assert(ADS_PointEditor.open(vehicle))
assert(editor.filter8.visible and editor.filter8.text == "ads_pointEditor_electrical")
local total = #editor.visiblePoints
editor:onFilterClick(editor.filter8)
assert(#editor.visiblePoints == total - 1)
editor:onFilterClick(editor.filter8)
local chassis = editPoint(authoredRows.chassisReach, 1.8)
assert(not editor.savePoints.disabled, "editing only the chassis grease reach should enable Save")
editor:onSavePoints()
assertSaved({[chassis] = 1.8})
assert(editor.savePoints.disabled)

editor:onRestoreDefault()
confirmRestore(true)
assert(next(authored) == nil)
local mixed = {}
for _, offset in pairs(authoredRows) do
    local x = 1.5 + offset[1]
    local row = editPoint(offset, x)
    if offset == authoredRows.heater then
        assert(row.label == "ads_pointEditor_heaterSocket" and row.icon == "images/icons/service/powerPlug.dds")
        assert(row.ids[1] == "electrical/blockHeater/socket" and row.group == "electrical")
    end
    if offset == authoredRows.sharedGrease then
        assert(#row.ids == 2, "one shared edit must move both inspection and grease access")
    end
    mixed[row] = x
end
mixed[editPoint(catalogOffset, 2.5)] = 2.5
assert(not editor.savePoints.disabled)
editor:onSavePoints()
assertSaved(mixed)
assert(editor.savePoints.disabled)
ADS_PointEditor.close()

authored = {}
-- A missing frame can make a stored marker fall back onto a healthy check.
-- Do not combine them into one edit or silently overwrite the stored marker.
local getSavedPositions = overrides.getSavedPositions
local lostId = "grease/hitchLubrication/marker"
overrides.getSavedPositions = function() return {}, {[lostId] = true} end
assert(ADS_PointEditor.open(vehicle))
assert(editor.statusText.text == "ads_pointEditor_missingAnchor")
local warningRow
for index, row in ipairs(editor.visiblePoints) do
    if row.ids[1] == lostId then warningRow = index end
end
editor:selectPoint(assert(warningRow))
assert(#editor.selected.ids == 1 and editor.selected.missingAnchor and editor.selected.label:sub(1, 1) == "!")
assert(editor.statusText.text == "ads_pointEditor_missingAnchor")
ADS_PointEditor.close()
overrides.getSavedPositions = getSavedPositions
overrides.getAnchor = function(_, node)
    if node == vehicle.rootNode then return tostring(node) end
end
assert(ADS_PointEditor.open(vehicle))
editPoint(authoredRows.fuel, 2.5)
editPoint(authoredRows.compressor, 2.6)
asyncRequest = {}
editor:onSavePoints()
assert(asyncRequest.id == nil and editor.pendingChange == nil and next(authored) == nil,
    "a save must not submit a partial request if an edited point has no anchor")
ADS_PointEditor.close()

-- Use the real header fluid rules and service geometry with the editor fixture.
dofile("scripts/core/ADS_Headers.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
ADS_VehicleProfile.getCatalogValue = function() end
ADS_VehicleProfile.getObjectCatalogValue = function() end
ADS_FieldServiceSkid.getDieselTank = function() end
overrides.resolve = function(_, id, offset, defaultsOnly)
    return not defaultsOnly and authored[id] or offset
end
asyncRequest = nil
local function headerRows(profile)
    local header = {rootNode = 1, spec_AdvancedDamageSystemImplement = {implementCapabilities = {header = profile}}}
    assert(ADS_PointEditor.open(header))
    local rows = {}
    for _, row in ipairs(editor.points) do
        if row.group == "fluids" or row.group == "drains" then
            for _, id in ipairs(row.ids) do rows[id] = row end
        end
    end
    return rows
end

local bothOils = {gearOilLiters = 5, hydraulicOilLiters = 25, hydraulicOilType = "utto"}
local rows = headerRows(bothOils)
local gearIds = {"fluid/gearOil/check", "fluid/gearOil/fill", "fluid/gearOil/opening",
    "drain/gearOil/outlet", "drain/gearOil/marker", "drain/gearOil/reach", "drain/gearOil/plug"}
for _, id in ipairs(gearIds) do
    local row = assert(rows[id], id)
    assert(row.label:find("ads_ws_consumable_gear_oil", 1, true))
    assert(row.icon == "images/icons/service/consumables/gearOil.dds")
    row.xyz[1] = -1.25
end
assert(rows["fluid/hydraulicOil/fill"].icon == "images/icons/service/consumables/transmissionHydraulicOil.dds")
editor:onSavePoints()
ADS_PointEditor.close()
rows = headerRows(bothOils)
for _, id in ipairs(gearIds) do approx(rows[id].original[1], -1.25) end
assert(authored["fluid/hydraulicOil/fill"] == nil)
ADS_PointEditor.close()
authored = {}
rows = headerRows({hydraulicOilLiters = 20})
assert(rows["fluid/hydraulicOil/fill"] and not rows["fluid/gearOil/fill"] and not rows["drain/gearOil/plug"])
ADS_PointEditor.close()
assert(next(headerRows({})) == nil, "no fluid rows on a header without its own oil circuits")
ADS_PointEditor.close()
