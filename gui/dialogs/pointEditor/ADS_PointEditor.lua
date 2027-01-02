-- ==========================================================
--                      POINT EDITOR
-- ==========================================================
-- Client-only screen. Edits a preview draft and waits for the authoritative
-- response before accepting a save or reset. Every row carries all its persisted
-- roles. A draft is submitted as a whole. Exports confirmed positions.
-- Back waits for a save or reset reply. A refusal or timeout keeps the draft
-- editable. Expired request IDs cannot complete a later attempt.
-- Flag missing saved parts and keep their fallback rows separate so editing
-- another role at the same location cannot overwrite a recoverable position.
-- A typed coordinate counts without Enter, and unsaved edits are never dropped silently.
-- The electrical filter exposes the cable socket on vehicles with a block heater.
-- Headers list only their own gear and hydraulic oil circuits, including drains.
-- Header grease points use the same mechanism names as the inspection report.
-- Harvester grease icons follow the selected vehicle's processing and unloading equipment.
ADS_PointEditor = ADS_PointEditor or {}
local M = ADS_PointEditor
local screenMt = Class(M, ScreenElement)
local SCREEN_NAME = "ADS_PointEditor"
local MOD_DIRECTORY = g_currentModDirectory
local XML_PATH = MOD_DIRECTORY .. "gui/dialogs/pointEditor/ADS_PointEditor.xml"
local nextRequestId = 0

local GROUPS = {"fluids", "drains", "filters", "inspection", "grease", "air", "zones", "electrical"}
local GROUP_COLORS = {
    fluids = {0.32, 0.74, 1}, drains = {1, 0.69, 0.26}, filters = {0.87, 0.62, 1},
    inspection = {0.85, 0.91, 1}, grease = {0.47, 0.86, 0.43}, air = {0.44, 0.88, 0.82},
    zones = {1, 0.58, 0.57}, electrical = {1, 0.9, 0.36}
}
local MARKER_DIAMETER, SELECTED_MARKER_DIAMETER = 0.024, 0.029
local AXIS_LABELS = {"X", "Y", "Z"}
local AXIS_COLORS = {{1, 0.28, 0.30}, {0.48, 0.95, 0.36}, {0.34, 0.66, 1}}
local FLUID_NAMES = {
    motorOil = "ads_ws_consumable_motor_oil", coolant = "ads_ws_consumable_coolant",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil", gearOil = "ads_ws_consumable_gear_oil"
}
local POINT_NAMES = {
    airFilter = "ads_inspection_air_filter", battery = "ads_inspection_section_battery",
    radiator = "ads_inspection_radiator", airIntake = "ads_inspection_air_duct",
    chassisLubrication = "ads_inspection_lubrication_chassis", hitchLubrication = "ads_inspection_lubrication_hitch",
    ptoLubrication = "ads_inspection_lubrication_pto",
    loaderLubrication = "ads_inspection_lubrication_loader", workUnitLubrication = "ads_inspection_lubrication_work_unit",
    harvestDriveLubrication = "ads_lubrication_point_harvest_drive",
    harvestProcessingLubrication = "ads_lubrication_point_harvest_processing",
    harvestUnloadingLubrication = "ads_lubrication_point_harvest_unloading",
    implementJointLubrication = "ads_lubrication_point_implement_joints",
    implementBearingLubrication = "ads_lubrication_point_implement_bearings",
    implementChainLubrication = "ads_lubrication_point_seed_chain",
    implementFasteners = "ads_fasteners_point_implement"
}

local function text(key)
    return g_i18n:getText(key)
end

local function editorText(key)
    return text("ads_pointEditor_" .. key)
end

function M.isUsable(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion
        or vehicle.adsPointEditorPreview or vehicle.rootNode == nil or vehicle.rootNode == 0
        or not entityExists(vehicle.rootNode) then return false end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()
    end
    return ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
end

local function collectPoints(vehicle, defaultsOnly, defaults, missing)
    local service = ADS_ServicePoints
    local hud = ADS_ServicePointHud
    local overrides = ADS_ServicePointOverrides
    local points, offsetsById = {}, {}
    local function add(group, label, offset, icon, role, radius)
        if offset == nil then return end
        local node = offset.node or vehicle.rootNode
        if node == 0 or not entityExists(node) then return end
        if role ~= nil then label = label .. " · " .. editorText(role) end
        local point = {
            group = group, label = label, icon = icon, sourceNode = node, radius = radius,
            original = {offset[1], offset[2], offset[3]}
        }
        points[#points + 1] = point
        return point
    end
    local function samePosition(a, b)
        if a == b then return true end
        if a == nil or b == nil then return false end
        return a.saveAnchor == b.saveAnchor and (a.node or vehicle.rootNode) == (b.node or vehicle.rootNode)
            and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
    end
    -- One editable row for roles that share both the original and the current
    -- position. Keep the IDs of all those roles when saving the row.
    local function addRoles(group, label, icon, family, key, candidates, radius)
        local rows = {}
        for _, candidate in ipairs(candidates) do
            local offset = candidate[2]
            if offset ~= nil then
                local id = overrides.pointId(family, key, candidate[1])
                offsetsById[id] = offset
                local default = defaults ~= nil and defaults[id] or offset
                local missingAnchor = missing and missing[id]
                local shared
                for _, other in ipairs(rows) do
                    if missingAnchor == other.missingAnchor and samePosition(offset, other.offset)
                        and samePosition(default, other.defaultOffset) then
                        shared = other
                        break
                    end
                end
                if shared ~= nil then
                    shared.ids[#shared.ids + 1] = id
                    if candidate[4] ~= nil then shared.label = label .. " · " .. editorText(candidate[4]) end
                else
                    local point = add(group, label, offset, icon, candidate[3], radius)
                    if point ~= nil then
                        point.offset, point.defaultOffset, point.ids = offset, default, {id}
                        point.missingAnchor = missingAnchor
                        rows[#rows + 1] = point
                    end
                end
            end
        end
    end

    local inspectionMarker = service.getInspectionOffset(vehicle, defaultsOnly)
    addRoles("inspection", editorText("mainInteractionPoint"), hud.getPointIconPath("inspection", vehicle),
        "manual", "inspection", {{"marker", inspectionMarker}})
    local isHeader = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
    local isMower = ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil
    local implementFluids = isHeader or isMower and vehicle.spec_AdvancedDamageSystemImplement ~= nil
    local function addFluid(key)
        local name = text(ADS_Consumables.getConsumableNameKey(vehicle, key, FLUID_NAMES[key]))
        local icon = hud.getPointIconPath(key, vehicle)
        local check = service.getInspectionFluidOffset(vehicle, key, true, defaultsOnly)
        local fill = service.getInspectionFluidOffset(vehicle, key, false, defaultsOnly)
        local opening = service.getFluidAccessOffset(vehicle, key, defaultsOnly)
        addRoles("fluids", name, icon, "fluid", key,
            {{"check", check, "check"}, {"fill", fill, "fill", "checkFill"}, {"opening", opening, "opening"}})

        local outlet = service.getDrainOutletOffset(vehicle, key, defaultsOnly)
        local marker, reach = service.getDrainInteractionOffset(vehicle, key, defaultsOnly)
        local plug = service.getDrainOffset(vehicle, key, defaultsOnly)
        addRoles("drains", name, icon, "drain", key, {{"outlet", outlet, "outlet"},
            {"marker", marker, "marker", "markerOutlet"}, {"reach", reach, "reach"}, {"plug", plug, "plug"}})
    end
    for _, key in ipairs(implementFluids and service.HEADER_FLUID_KEYS or service.DRAIN_KEYS) do
        if not implementFluids or ADS_Consumables.isConsumableApplicable(vehicle, key) then addFluid(key) end
    end
    if isMower and not implementFluids and ADS_Consumables.isConsumableApplicable(vehicle, "gearOil") then
        addFluid("gearOil")
    end
    local _, fuelNode = ADS_FieldServiceSkid.getDieselTank(vehicle)
    if fuelNode ~= nil then
        local fuel = service.getFuelInteractionOffset(vehicle, fuelNode, defaultsOnly)
        addRoles("fluids", text("ads_vs_value_diesel"), hud.getPointIconPath("diesel"),
            "fuel", "diesel", {{"fill", fuel, "fill"}})
    end

    for _, key in ipairs(ADS_Consumables.FIELD_FILTER_KEYS) do
        local name = text(ADS_Consumables.getFieldFilterNameKey(key, vehicle))
        local icon = hud.getPointIconPath(key)
        local marker, reach = service.getFilterInteractionOffset(vehicle, key, defaultsOnly)
        local filter = service.getFilterOffset(vehicle, key, defaultsOnly)
        addRoles("filters", name, icon, "filter", key,
            {{"marker", marker}, {"reach", reach, "reach"}, {"body", filter, marker ~= nil and "body" or nil}})
    end
    local seenPoints = {}
    for _, key in ipairs(service.INSPECTION_POINT_KEYS) do
        seenPoints[key] = true
        local group = service.isLubricationPointKey(key) and "grease"
            or (key == "airFilter" and "filters" or "inspection")
        local check = service.getInspectionPointOffset(vehicle, key, true, defaultsOnly)
        local icon = hud.getPointIconPath(key, vehicle)
        if group == "grease" then
            if service.isHarvestLubricationPointKey ~= nil and service.isHarvestLubricationPointKey(key) then
                -- A model without a confirmed panel can still be authored in the
                -- editor. This seed is never exposed as an in-world service point.
                local label = ADS_Consumables.getConsumableNameKey(vehicle, key, POINT_NAMES[key])
                local marker = service.getEditableHarvestGreaseOffset(vehicle, key, defaultsOnly)
                addRoles(group, text(label), icon, "grease", key, {{"marker", marker}})
            else
                local grease = service.getLubricationPointOffset(vehicle, key, defaultsOnly)
                local label = isMower and ADS_Consumables.getConsumableNameKey(vehicle, key, POINT_NAMES[key]) or POINT_NAMES[key]
                addRoles(group, text(label), icon, "grease", key, {{"check", check}, {"marker", grease, "reach"}})
            end
        else
            addRoles(group, text(POINT_NAMES[key]), icon, "manual", key, {{"marker", check}})
        end
    end
    for _, key in ipairs(service.LUBRICATION_POINT_KEYS or {}) do
        if not seenPoints[key] then
            local grease = service.getLubricationPointOffset(vehicle, key, defaultsOnly)
            local loader = key == "implementJointLubrication" and ADS_ImplementState ~= nil
                and ADS_ImplementState.isDetachedFrontLoader(vehicle)
            local label = loader and "ads_inspection_lubrication_loader" or POINT_NAMES[key] or key
            if grease ~= nil and (isHeader or isMower) then
                label = ADS_Consumables.getConsumableNameKey(vehicle, key, label)
            end
            local icon = loader and "images/icons/service/consumables/loaderLubrication.dds" or hud.getPointIconPath(key, vehicle)
            addRoles("grease", text(label), icon, "grease", key, {{"marker", grease}})
        end
    end
    if service.getImplementFastenersOffset ~= nil then
        local fastenersKey = service.IMPLEMENT_FASTENERS_KEY or "implementFasteners"
        local marker = service.getImplementFastenersOffset(vehicle, defaultsOnly)
        addRoles(
            "inspection",
            text(POINT_NAMES[fastenersKey] or fastenersKey),
            hud.getPointIconPath(fastenersKey),
            "fasteners",
            fastenersKey,
            {{"marker", marker}}
        )
    end
    local airOutlet = service.getAirSupplyOffset(vehicle, defaultsOnly)
    addRoles("air", text("ads_air_supply_point"), hud.getPointIconPath("airSupply"),
        "air", "supply", {{"marker", airOutlet}})
    if ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then
        local socket, automatic = service.getHeaterSocketOffset(vehicle, defaultsOnly)
        if automatic and not defaultsOnly then
            socket = {ADS_PowerOutletView.getSocketFace(vehicle, socket, true)}
        end
        addRoles("electrical", editorText("heaterSocket"), "images/icons/service/powerPlug.dds",
            "electrical", "blockHeater", {{"socket", socket}})
    end
    local airZones = service.getBlowOutZones(vehicle, defaultsOnly)
    for _, key in ipairs(service.BLOW_OUT_ZONE_KEYS) do
        local spheres = airZones ~= nil and airZones[key] or {}
        for index, sphere in ipairs(spheres) do
            addRoles("air", text(POINT_NAMES[key]) .. (#spheres > 1 and " " .. index or ""),
                hud.getPointIconPath(key), "blowOut", key, {{tostring(index), sphere.offset, "blowOut"}}, sphere.radius)
        end
    end
    for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
        local label = zone.definition.label or "ads_inspection_zone_" .. zone.id
        local marker = service.getInspectionZoneOffset(vehicle, zone.id, defaultsOnly)
        addRoles("zones", text(label), hud.getZoneIconPath(zone), "zone", zone.id, {{"marker", marker}})
    end
    for _, finding in ipairs(service.getVisualFindings(vehicle)) do
        local def = ADS_Components.getComponentDefinition(finding.componentId)
        local name = finding.componentNameKey or (def ~= nil and def.name) or finding.textKey
        local marker = service.getFindingOffset(vehicle, finding.componentId, defaultsOnly)
        addRoles("zones", text(name), hud.getFindingIconPath(finding.componentId),
            "finding", finding.componentId, {{"marker", marker, "finding"}})
    end
    return points, offsetsById
end

-- ==========================================================
--                   SCREEN AND CONTROLS
-- ==========================================================

function M.new()
    -- FS25 exposes the XML IDs as fields during g_gui:loadGui.
    return ScreenElement.new(nil, screenMt)
end

function M.open(vehicle)
    if g_gui == nil or not ADS_ServicePointOverrides.isLocalAdmin() then return false end
    if g_gui.currentGuiName == SCREEN_NAME then return true end
    if not M.isUsable(vehicle) or g_gui:getIsGuiVisible() then return false end
    local screen = M.INSTANCE
    if screen == nil or g_gui.guis[SCREEN_NAME] == nil then
        screen = M.new()
        if g_gui:loadGui(XML_PATH, SCREEN_NAME, screen) == nil then return false end
        M.INSTANCE = screen
    end
    screen.vehicle = vehicle
    return g_gui:showGui(SCREEN_NAME) ~= nil
end

function M.close()
    if g_gui ~= nil and g_gui.currentGuiName == SCREEN_NAME then g_gui:showGui(nil) end
end

-- Pixel metrics of ADS_PointEditor.xml: the footer and sidebar give the screen
-- unit, the rows next to the scrollbar are narrower.
local FOOTER_HEIGHT, SIDEBAR_WIDTH = 40, 442
local PANEL_GAP, PANEL_WIDTH, PANEL_BORDER = 10, 422, 2
local LIST_PADDING, LIST_TITLE_HEIGHT = 10, 32
local LIST_WIDTH, LIST_SCROLL_WIDTH = 402, 388
local ROW_STEP, ROW_SPACING = 40, 3

local function updateListWidth(self)
    local contentHeight = (#(self.visiblePoints or {}) * ROW_STEP - ROW_SPACING) * self.pixelUnitY
    local scrolls = contentHeight > self.listHeight
    self.pointList:setSize((scrolls and LIST_SCROLL_WIDTH or LIST_WIDTH) * self.pixelUnitX, self.listHeight)
    self.pointSliderBox:setVisible(scrolls)
end

local function layout(self)
    local width, height = unpack(self.editorRoot.absSize)
    local rootX = self.editorRoot.absPosition[1]
    if width == self.layoutWidth and height == self.layoutHeight and rootX == self.layoutX then return end
    self.layoutWidth, self.layoutHeight, self.layoutX = width, height, rootX

    local footerHeight = self.footer.size[2]
    local sidebarWidth = self.sidebar.size[1]
    local unitX, unitY = sidebarWidth / SIDEBAR_WIDTH, footerHeight / FOOTER_HEIGHT
    self.pixelUnitX, self.pixelUnitY = unitX, unitY
    local panelX, gap = PANEL_GAP * unitX, PANEL_GAP * unitY
    local workHeight = height - footerHeight
    -- Fill the screen horizontally even when the editor root is inset by the GUI safe area.
    local viewportX = -rootX
    local viewportWidth = 1 - sidebarWidth
    local sidebarX = viewportX + viewportWidth

    self.footer:setSize(width, footerHeight)
    self.actionBar:setSize(width - 2 * self.actionBar.position[1], footerHeight)
    self.viewport:setPosition(viewportX, footerHeight)
    self.viewport:setSize(viewportWidth, workHeight)
    self.sidebar:setPosition(sidebarX, footerHeight)
    self.sidebar:setSize(sidebarWidth, workHeight)

    local filtersBottom = workHeight - self.filters.size[2] - gap
    self.filters:setPosition(panelX, filtersBottom)
    local pointsBottom = self.details.size[2] + 2 * gap
    local pointsHeight = math.max(filtersBottom - gap - pointsBottom, 0)
    self.pointsPanel:setPosition(panelX, pointsBottom)
    self.pointsPanel:setSize(PANEL_WIDTH * unitX, pointsHeight)
    self.pointsSurface:setSize((PANEL_WIDTH - 2 * PANEL_BORDER) * unitX, pointsHeight - 2 * PANEL_BORDER * unitY)
    self.pointsTitle:setPosition(self.pointsTitle.position[1], pointsHeight - LIST_TITLE_HEIGHT * unitY)
    self.listHeight = math.max(pointsHeight - (LIST_PADDING + LIST_TITLE_HEIGHT) * unitY, 0)
    self.pointSliderBox:setSize(self.pointSliderBox.size[1], self.listHeight)
    updateListWidth(self)
end

local function collectEditablePoints(self)
    local overrides = ADS_ServicePointOverrides
    local defaults
    if self.canSavePoints then
        local _, offsets = collectPoints(self.vehicle, true)
        defaults = offsets
    end
    local _, missing = overrides.getSavedPositions(self.vehicle)
    self.hasMissingAnchor = missing ~= nil
    local points = collectPoints(self.vehicle, false, defaults, missing)
    for _, point in ipairs(points) do
        if point.missingAnchor then point.label = "! " .. point.label end
        if self.canSavePoints then
            point.saveAnchor = point.offset.saveAnchor or overrides.getAnchor(self.vehicle, point.sourceNode)
            if point.saveAnchor == overrides.EXTERNAL_ANCHOR then
                local root = self.vehicle.rootNode
                point.original = {localToLocal(point.sourceNode, root, unpack(point.original))}
                point.sourceNode = root
            end
        end
    end
    return points
end

function M:onOpen()
    M:superClass().onOpen(self)
    layout(self)
    self.coords = {self.coordX, self.coordY, self.coordZ}
    self.groups, self.visiblePoints = {}, {}
    for i, group in ipairs(GROUPS) do
        self.groups[group] = true
        local r, g, b = unpack(GROUP_COLORS[group])
        self["filterMark" .. i].color = {r, g, b, 1}
    end
    self.restoreDefault:setImageFilename(nil, MOD_DIRECTORY .. "images/icons/workshop/vehicle_setup_undo.dds")
    self.exportPoints:setImageFilename(nil, MOD_DIRECTORY .. "images/icons/workshop/workshop_export.dds")
    self.canSavePoints = ADS_ServicePointOverrides.canSave(self.vehicle)
    self.profileKey, self.revision = ADS_ServicePointOverrides.getEditVersion(self.vehicle)
    self.points = collectEditablePoints(self)
    self.scene = ADS_PointEditorScene.open(self.vehicle, self.points)
    self.previewLoading = self.scene ~= nil and self.scene.loading == true
    self.pointList:setDataSource(self)
    self.pointList:setDelegate(self)
    self:refreshList()
end

function M:onClose()
    for _, input in ipairs(self.coords or {}) do
        if input.forcePressed then input:setForcePressed(false) end
    end
    ADS_PointEditorScene.close(self.scene)
    self.scene, self.vehicle, self.selected, self.drag, self.cameraDrag = nil, nil, nil, nil, nil
    self.typing = nil
    self.points, self.visiblePoints, self.groups = {}, {}, {}
    self.markers, self.handles, self.mouseX, self.mouseY = nil, nil, nil, nil
    self.previewLoading, self.hasMissingAnchor = nil, nil
    self.canSavePoints, self.profileKey, self.revision, self.pendingChange = nil, nil, nil, nil
    self.layoutWidth, self.layoutHeight, self.layoutX = nil, nil, nil
    M:superClass().onClose(self)
end

function M:refreshList()
    local visible, selectedIndex = {}, nil
    for _, point in ipairs(self.points) do
        if self.groups[point.group] then
            visible[#visible + 1] = point
            if self.selected == point then selectedIndex = #visible end
        end
    end
    self.visiblePoints = visible
    self.markers, self.handles = nil, nil
    if selectedIndex == nil then self.selected, self.drag = nil, nil end
    updateListWidth(self)
    self.reloadingList = true
    self.pointList:reloadData()
    if selectedIndex ~= nil then self.pointList:setSelectedItem(1, selectedIndex, false, false) end
    self.reloadingList = false
    for i, group in ipairs(GROUPS) do
        local button = self["filter" .. i]
        if group == "electrical" then button:setVisible(ADS_VehicleProfile.hasEngineBlockHeater(self.vehicle)) end
        button:setText(editorText(group))
        self["filterSurface" .. i]:setSelected(self.groups[group])
    end
    self:refreshSelection()
end

function M:getNumberOfSections()
    return 1
end

function M:getNumberOfItemsInSection()
    return #self.visiblePoints
end

function M:getCellTypeForItemInSection()
    return "pointRow"
end

function M:populateCellForItemInSection(_, _, index, cell)
    local point = self.visiblePoints[index]
    cell:getAttribute("label"):setText(point ~= nil and point.label or "")
    local icon = cell:getAttribute("pointIcon")
    local hasIcon = point ~= nil and point.icon ~= nil
    icon:setVisible(hasIcon)
    if hasIcon then
        local r, g, b = unpack(GROUP_COLORS[point.group])
        icon:setImageFilename(MOD_DIRECTORY .. point.icon)
        icon:setImageColor(nil, r, g, b, 1)
    end
end

function M:selectPoint(index)
    self:commitTyping()
    local point = self.visiblePoints[index]
    if point ~= self.selected then
        self.selected, self.drag = point, nil
        self.handles = nil
        self:refreshSelection()
    end
end

function M:onListSelectionChanged(_, _, index)
    if not self.reloadingList then self:selectPoint(index) end
end

function M:onPointClick(_, _, index)
    self:selectPoint(index)
end

function M:onFilterClick(button)
    self:commitTyping()
    for i, group in ipairs(GROUPS) do
        if self["filter" .. i] == button then
            self.groups[group] = not self.groups[group]
            self:refreshList()
            return
        end
    end
end

local function hasDraftChange(point)
    local xyz, original = point.xyz, point.original
    return xyz ~= nil and (xyz[1] ~= original[1] or xyz[2] ~= original[2] or xyz[3] ~= original[3])
end

local function hasUnsavedEdits(self)
    for _, point in ipairs(self.points) do
        if hasDraftChange(point) and point.saveAnchor ~= nil then return true end
    end
    return false
end

function M:refreshPointActions()
    local hasDraft, canSave = false, false
    local ready = self.scene ~= nil and self.scene.active and self.drag == nil and self.pendingChange == nil
    if ready then
        for _, point in ipairs(self.points) do
            if hasDraftChange(point) then
                hasDraft = true
                if point.saveAnchor ~= nil then canSave = true break end
            end
        end
    end
    local canExport = ADS_ServicePointOverrides.canExport(self.vehicle)
    self.backButton:setDisabled(self.pendingChange ~= nil)
    self.savePoints:setDisabled(not canSave)
    self.restoreDefault:setDisabled(not ready or not self.canSavePoints or not (canExport or hasDraft))
    self.exportPoints:setDisabled(not canExport or self.drag ~= nil or self.pendingChange ~= nil)
end

function M:refreshSelection()
    local point = self.selected
    self.pointTitle:setText(point ~= nil and point.label or editorText("select"))
    self.nodeText:setText(point ~= nil and point.node ~= nil and getName(point.node) or "")
    self.resetPoint:setDisabled(point == nil or point.xyz == nil or self.pendingChange ~= nil)
    self.focusPoint:setDisabled(point == nil or self.scene == nil or not self.scene.active)
    self:refreshPointActions()
    self.statusText:setText((self.pendingChange ~= nil and editorText("savePending"))
        or (self.previewLoading and editorText("loading"))
        or ((self.scene == nil or self.scene.camera == nil) and editorText("previewError"))
        or (self.hasMissingAnchor and (point == nil or point.missingAnchor) and editorText("missingAnchor"))
        or (point ~= nil and point.saveAnchor == nil and editorText("previewOnly"))
        or (#self.visiblePoints == 0 and editorText("empty") or ""))
    for axis, input in ipairs(self.coords) do
        if input.forcePressed then input:setForcePressed(false) end
        input:setDisabled(point == nil or point.xyz == nil or self.pendingChange ~= nil)
        input:setText(point ~= nil and string.format("%.3f", point.xyz and point.xyz[axis] or point.original[axis]) or "")
    end
end

local function parseCoordinate(value)
    local normalized = value:match("^%s*(.-)%s*$"):gsub(",", ".")
    if normalized:match("^[+-]?%d*%.?%d*$") == nil then return nil end
    local number = tonumber(normalized)
    if number ~= nil and number > -math.huge and number < math.huge then return number end
end

local function formatCoordinate(value)
    return string.format("%.3f", value)
end

local function showCoordinate(self, axis)
    if self.selected == nil or self.selected.xyz == nil or self.pendingChange ~= nil then return end
    self.coords[axis]:setText(formatCoordinate(self.selected.xyz[axis]))
    self.statusText:setText("")
end

local function applyCoordinate(self, axis, value)
    local point = self.selected
    if point == nil or point.xyz == nil or self.pendingChange ~= nil then return true end
    local number = parseCoordinate(value)
    -- The field shows three decimals. Leaving it untouched must not round the point.
    if number ~= nil and value ~= formatCoordinate(point.xyz[axis]) then
        point.xyz[axis] = number
        self:refreshPointActions()
    end
    showCoordinate(self, axis)
    if number == nil then self.statusText:setText(editorText("invalid")) end
    return number ~= nil
end

-- Clicking elsewhere ends text input without Enter. Apply the last typed value then,
-- before the selection, a save or an export can replace it. False for invalid text.
function M:commitTyping()
    local typing = self.typing
    self.typing = nil
    if typing == nil or typing.point ~= self.selected then return true end
    local input = self.coords[typing.axis]
    if input.forcePressed then
        typing.text = input:getText()
        input:setForcePressed(false)
    end
    return applyCoordinate(self, typing.axis, typing.text)
end

function M:trackTyping()
    for axis, input in ipairs(self.coords) do
        if input.forcePressed then
            if self.typing ~= nil and self.typing.axis ~= axis then self:commitTyping() end
            self.typing = {axis = axis, point = self.selected, text = input:getText()}
            return
        end
    end
    if self.typing ~= nil then self:commitTyping() end
end

function M:onCoordEnter(input)
    self.typing = nil
    for axis, element in ipairs(self.coords) do
        if element == input then
            applyCoordinate(self, axis, input:getText())
            return
        end
    end
end

-- Only Escape discards the typed value. The element may report a lost focus here too.
function M:onCoordCancel(input)
    for axis, element in ipairs(self.coords) do
        if element == input then
            if self.typing ~= nil and self.typing.axis == axis and not Input.isKeyPressed(Input.KEY_esc) then
                self:commitTyping()
            else
                self.typing = nil
                showCoordinate(self, axis)
            end
            return
        end
    end
end

function M:onResetPoint()
    self.typing = nil
    if self.selected == nil or self.selected.xyz == nil or self.pendingChange ~= nil then return end
    self.selected.xyz = {unpack(self.selected.original)}
    self:refreshSelection()
end

local CHANGE_FAILURES = {
    denied = "ads_vs_result_noAccess",
    unavailable = "ads_pointEditor_saveUnavailable",
    invalid = "ads_pointEditor_saveRejected",
    stale = "ads_pointEditor_saveStale",
    busy = "ads_pointEditor_saveBusy",
    timeout = "ads_pointEditor_saveTimeout",
    failed = "ads_pointEditor_saveFailed"
}

function M.onChangeResult(requestId, result, revision)
    local self = M.INSTANCE
    local pending = self ~= nil and self.pendingChange or nil
    if pending == nil or pending.id ~= requestId then return end
    self.pendingChange = nil
    if not M.isUsable(self.vehicle) or not ADS_ServicePointOverrides.isLocalAdmin() then
        M.close()
        return
    end
    if result ~= ADS_ServicePointOverrides.RESULT.OK then
        self:refreshSelection()
        self.statusText:setText(text(CHANGE_FAILURES[result] or CHANGE_FAILURES.failed))
        return
    end
    self.revision = revision
    if pending.reset then
        self.selected, self.drag, self.cameraDrag = nil, nil, nil
        self.points = collectEditablePoints(self)
        ADS_PointEditorScene.bindPoints(self.scene, self.vehicle, self.points)
        self:refreshList()
        self.statusText:setText(editorText("defaultsRestored"))
    else
        -- Read the positions back: this shows what was really stored, and automatic
        -- points may have made room for a moved one.
        local selectedId = self.selected ~= nil and self.selected.ids[1] or nil
        self.selected = nil
        self.points = collectEditablePoints(self)
        ADS_PointEditorScene.bindPoints(self.scene, self.vehicle, self.points)
        for _, point in ipairs(self.points) do
            for _, id in ipairs(point.ids) do
                if id == selectedId then self.selected = point end
            end
        end
        self:refreshList()
        self.statusText:setText(editorText("saved"))
    end
end

local function requestChange(self, changes)
    nextRequestId = nextRequestId + 1
    local id = nextRequestId
    self.pendingChange = {id = id, reset = changes == nil, remainingMs = ADS_Config.SERVICE_POINTS.EDITOR_REQUEST_TIMEOUT_MS}
    self:refreshSelection()
    local result, revision = ADS_ServicePointOverrides.requestChange(self.vehicle, self.profileKey, self.revision, changes, id)
    if result ~= nil then M.onChangeResult(id, result, revision) end
end

function M:onRestoreDefault()
    if not self.canSavePoints or self.scene == nil or not self.scene.active
        or self.drag ~= nil or self.pendingChange ~= nil or not M.isUsable(self.vehicle) then return end
    local vehicle, scene = self.vehicle, self.scene
    YesNoDialog.show(function(confirmed)
        if not confirmed or self.scene ~= scene or self.vehicle ~= vehicle or not M.isUsable(vehicle) then return end
        if self.pendingChange == nil then requestChange(self, nil) end
    end, nil, editorText("restoreConfirm"), editorText("restoreDefault"))
end

function M:onSavePoints()
    if not self:commitTyping() then return end
    if not self.canSavePoints or self.drag ~= nil or self.pendingChange ~= nil or not M.isUsable(self.vehicle) then return end
    local changes = {}
    for _, point in ipairs(self.points) do
        if hasDraftChange(point) then
            if point.saveAnchor == nil then
                self.statusText:setText(editorText("saveUnavailable"))
                return
            end
            local x, y, z = ADS_PointEditorScene.getSavePosition(point)
            for _, id in ipairs(point.ids) do
                changes[id] = {x, y, z, anchor = point.saveAnchor}
            end
        end
    end
    if next(changes) == nil then return end
    requestChange(self, changes)
end

function M:onExportPoints()
    if not self:commitTyping() then return end
    local vehicle = self.vehicle
    local overrides = ADS_ServicePointOverrides
    if self.drag ~= nil or self.pendingChange ~= nil or not overrides.canExport(vehicle) then return end
    if hasUnsavedEdits(self) then
        InfoDialog.show(editorText("exportUnsaved"))
        return
    end
    local path = overrides.export(vehicle)
    if path ~= nil then
        InfoDialog.show(string.format(editorText("exportDone"), path))
    else
        InfoDialog.show(editorText("exportFailed"))
    end
end

function M:onFocusPoint()
    if self.scene ~= nil and self.scene.active and self.selected ~= nil and self.drag == nil then
        ADS_PointEditorScene.focus(self.scene, self.selected)
    end
end

function M:onResetView()
    if self.scene ~= nil and self.scene.active and self.drag == nil then
        ADS_PointEditorScene.resetView(self.scene)
    end
end

function M:onClickBack()
    if self.pendingChange ~= nil then return end
    for axis, input in ipairs(self.coords or {}) do
        if input.forcePressed then
            self.typing = nil
            input:setForcePressed(false)
            showCoordinate(self, axis)
            return
        end
    end
    self:commitTyping()
    if self.drag ~= nil then
        self.drag.point.xyz[self.drag.axis] = self.drag.original
        self.drag = nil
        self:refreshSelection()
        return
    end
    if hasUnsavedEdits(self) then
        local scene = self.scene
        YesNoDialog.show(function(confirmed)
            if confirmed and self.scene == scene and self.pendingChange == nil then M.close() end
        end, nil, editorText("discardConfirm"), editorText("discardTitle"))
        return
    end
    M.close()
end

-- ==========================================================
--                     VIEWPORT INPUT
-- ==========================================================

local function viewportPosition(self, x, y)
    local pos, size = self.viewport.absPosition, self.viewport.absSize
    return (x - pos[1]) / size[1], (y - pos[2]) / size[2]
end

function M:keyEvent(_unicode, sym, _modifier, isDown)
    if not isDown or sym ~= Input.KEY_f then return end
    for _, input in ipairs(self.coords) do
        if input.forcePressed then return end
    end
    self:onFocusPoint()
end

local function segmentDistanceSquared(x, y, handle)
    local dx, dy = handle.x2 - handle.x1, handle.y2 - handle.y1
    local t = math.clamp(((x - handle.x1) * dx + (y - handle.y1) * dy) / (dx * dx + dy * dy), 0.25, 1)
    return (x - handle.x1 - dx * t)^2 + (y - handle.y1 - dy * t)^2
end

function M:getHoveredHandle(x, y)
    local axis, best = nil, 9^2
    for index = 1, 3 do
        local handle = self.handles and self.handles[index]
        if handle ~= nil then
            local distance = segmentDistanceSquared(x, y, handle)
            if distance < best then axis, best = index, distance end
        end
    end
    return axis
end

function M:selectFromViewport(x, y, u, v)
    local axis = self:getHoveredHandle(x, y)
    if axis ~= nil and self.selected ~= nil and self.pendingChange == nil then
        self:commitTyping()
        self.drag = ADS_PointEditorScene.beginDrag(self.scene, self.selected, axis, u, v)
        if self.drag ~= nil then self:refreshPointActions() end
        return
    end
    local bestIndex, bestDistance = nil, math.huge
    for _, marker in ipairs(self.markers or {}) do
        local distance = (x - marker.x)^2 + (y - marker.y)^2
        if distance <= marker.radius^2 and (distance < bestDistance
            or (distance == bestDistance and self.visiblePoints[marker.index] == self.selected)) then
            bestIndex, bestDistance = marker.index, distance
        end
    end
    if bestIndex ~= nil then
        self:selectPoint(bestIndex)
        self.pointList:setSelectedItem(1, bestIndex, true, true)
    end
end

function M:mouseEvent(x, y, isDown, isUp, button)
    local scene = self.scene
    if scene == nil or not scene.active then return end
    local u, v = viewportPosition(self, x, y)
    self.mouseX, self.mouseY = u * scene.width, v * scene.heightPixels
    if self.drag ~= nil then
        if isUp and button == Input.MOUSE_BUTTON_LEFT then
            self.drag = nil
            self:refreshPointActions()
        else
            ADS_PointEditorScene.drag(scene, self.drag, u, v)
            showCoordinate(self, self.drag.axis)
        end
        return
    end
    if self.cameraDrag ~= nil then
        local previous = self.cameraDrag
        if isUp and button == Input.MOUSE_BUTTON_MIDDLE then
            self.cameraDrag = nil
        else
            ADS_PointEditorScene.moveCamera(scene, u - previous.u, v - previous.v, previous.pan)
            previous.u, previous.v = u, v
        end
        return
    end
    if not isDown or u < 0 or u > 1 or v < 0 or v > 1 then return end
    if button == Input.MOUSE_BUTTON_MIDDLE then
        self.cameraDrag = {u = u, v = v,
            pan = Input.isKeyPressed(Input.KEY_lshift) or Input.isKeyPressed(Input.KEY_rshift)}
    elseif button == Input.MOUSE_BUTTON_WHEEL_UP then
        ADS_PointEditorScene.zoom(scene, 0.86)
    elseif button == Input.MOUSE_BUTTON_WHEEL_DOWN then
        ADS_PointEditorScene.zoom(scene, 1 / 0.86)
    elseif button == Input.MOUSE_BUTTON_LEFT then
        self:selectFromViewport(self.mouseX, self.mouseY, u, v)
    end
end

function M:update(dt)
    M:superClass().update(self, dt)
    if not M.isUsable(self.vehicle) or not ADS_ServicePointOverrides.isLocalAdmin() then M.close() return end
    local pending = self.pendingChange
    if pending ~= nil then
        pending.remainingMs = pending.remainingMs - dt
        -- The server may still apply the request. Keep the revision and draft
        -- until a confirmed change, and never retry automatically.
        if pending.remainingMs <= 0 then M.onChangeResult(pending.id, "timeout") end
    end
    layout(self)
    self:trackTyping()
    if self.drag ~= nil and not Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT) then
        self.drag = nil
        self:refreshPointActions()
    end
    if self.cameraDrag ~= nil and not Input.isMouseButtonPressed(Input.MOUSE_BUTTON_MIDDLE) then self.cameraDrag = nil end
    if self.scene == nil then return end
    if self.scene.camera ~= nil then
        ADS_PointEditorScene.setViewport(self.scene, self.viewport.absPosition, self.viewport.absSize)
    end
    if self.previewLoading and not self.scene.loading then
        self.previewLoading = false
        self:refreshSelection()
    end
end

-- ==========================================================
--                    MARKERS AND AXES
-- ==========================================================

local function inside(u, v)
    return u ~= nil and u >= 0 and u <= 1 and v >= 0 and v <= 1
end

local function drawZone(scene, point, pos, size)
    local cx, cy, cz = ADS_PointEditorScene.worldPosition(point)
    local radius = point.radius
    local r, g, b = unpack(GROUP_COLORS[point.group])
    for plane = 1, 3 do
        local previousX, previousY
        for i = 0, 24 do
            local angle = i * math.pi / 12
            local a, c = math.cos(angle) * radius, math.sin(angle) * radius
            local x, y, z = cx, cy, cz
            if plane == 1 then
                x, y = x + a, y + c
            elseif plane == 2 then
                x, z = x + a, z + c
            else
                y, z = y + a, z + c
            end
            local u, v = ADS_PointEditorScene.project(scene, x, y, z)
            if inside(u, v) then
                local sx, sy = pos[1] + u * size[1], pos[2] + v * size[2]
                if previousX ~= nil then
                    drawLine2D(previousX, previousY, sx, sy, g_pixelSizeX, r, g, b, 0.6)
                end
                previousX, previousY = sx, sy
            else
                previousX, previousY = nil, nil
            end
        end
    end
end

function M:drawHandles(point, u, v, pos, size)
    local scene = self.scene
    local x1, y1 = u * scene.width, v * scene.heightPixels
    local worldLength = math.max(scene.distance * 0.11, 0.06)
    for axis = 1, 3 do
        local x2, y2 = ADS_PointEditorScene.axisEnd(scene, point, axis, worldLength)
        if x2 ~= nil then
            local dx, dy = x2 * scene.width - x1, y2 * scene.heightPixels - y1
            local pixels = math.sqrt(dx * dx + dy * dy)
            if pixels >= 10 then
                local scale = math.min(1, 76 / pixels)
                x2, y2 = (x1 + dx * scale) / scene.width, (y1 + dy * scale) / scene.heightPixels
                if inside(x2, y2) then
                    self.handles[axis] = {x1 = x1, y1 = y1, x2 = x2 * scene.width, y2 = y2 * scene.heightPixels}
                end
            end
        end
    end
    local hovered = self.mouseX ~= nil and self:getHoveredHandle(self.mouseX, self.mouseY) or nil
    for axis, handle in pairs(self.handles) do
        local color = AXIS_COLORS[axis]
        local active = axis == hovered or (self.drag ~= nil and self.drag.axis == axis)
        local sx, sy = pos[1] + u * size[1], pos[2] + v * size[2]
        local ex, ey = pos[1] + handle.x2 / scene.width * size[1],
            pos[2] + handle.y2 / scene.heightPixels * size[2]
        local r, g, b = unpack(color)
        local thickness = (active and 4 or 2) * g_pixelSizeX
        drawLine2D(sx, sy, ex, ey, thickness, r, g, b, 1)
        local dx, dy = handle.x2 - x1, handle.y2 - y1
        local length = math.sqrt(dx * dx + dy * dy)
        dx, dy = dx / length, dy / length
        for _, side in ipairs({-1, 1}) do
            drawLine2D(ex, ey, ex + (-dx * 10 + dy * 5 * side) * g_pixelSizeX,
                ey + (-dy * 10 - dx * 5 * side) * g_pixelSizeY, thickness, r, g, b, 1)
        end
        setTextColor(r, g, b, 1)
        renderText(ex + 6 * g_pixelSizeX, ey + 3 * g_pixelSizeY, 15 * g_pixelSizeY, AXIS_LABELS[axis])
    end
end

local function drawFrame(x, y, width, height)
    drawFilledRect(x, y, width, height, 0.0066, 0.0066, 0.0066, 1)
end

function M:draw()
    local pos, size = self.viewport.absPosition, self.viewport.absSize
    local right, top = pos[1] + size[1], pos[2] + size[2]
    local scene = self.scene
    local active = scene ~= nil and scene.active
    if active then
        -- Leave only the preview rectangle open to the game camera.
        drawFrame(0, 0, 1, pos[2])
        drawFrame(0, top, 1, 1 - top)
        drawFrame(0, pos[2], pos[1], size[2])
        drawFrame(right, pos[2], 1 - right, size[2])
    else
        drawFrame(0, 0, 1, 1)
    end
    M:superClass().draw(self)
    if not active then return end
    self.markers, self.handles = {}, {}
    if self.selected ~= nil and self.selected.radius ~= nil then
        drawZone(scene, self.selected, pos, size)
    end
    local activeU, activeV
    local hud = ADS_ServicePointHud
    for index, point in ipairs(self.visiblePoints) do
        local u, v = ADS_PointEditorScene.project(scene, ADS_PointEditorScene.worldPosition(point))
        if inside(u, v) then
            local selected = point == self.selected
            local diameter = selected and SELECTED_MARKER_DIAMETER or MARKER_DIAMETER
            self.markers[#self.markers + 1] = {index = index, x = u * scene.width, y = v * scene.heightPixels,
                radius = diameter * 0.5 / g_pixelSizeY}
            if selected then
                activeU, activeV = u, v
            else
                hud.drawPointBadge(point.icon, pos[1] + u * size[1], pos[2] + v * size[2],
                    diameter, GROUP_COLORS[point.group], pos[1], pos[2], right, top)
            end
        end
    end
    if activeU ~= nil then
        hud.drawPointBadge(self.selected.icon, pos[1] + activeU * size[1], pos[2] + activeV * size[2],
            SELECTED_MARKER_DIAMETER, GROUP_COLORS[self.selected.group], pos[1], pos[2], right, top)
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextBold(true)
        self:drawHandles(self.selected, activeU, activeV, pos, size)
        setTextBold(false)
        setTextColor(1, 1, 1, 1)
    end
end
