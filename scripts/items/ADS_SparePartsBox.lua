-- ==========================================================
--                      SPARE PARTS BOX
-- ==========================================================
-- One visible filter-box mesh serves all sizes. S/M/L bodies have baked mesh
-- collisions: FS25 forbids scaling a dynamic root, and scaling a cooked compound
-- child does not safely resize its physics. Only the visible mesh is scaled.
-- Loose filters use dedicated bodies with curved lettering and tier badges.
-- All bodies use the same saved identity, part condition and reservation.
-- A hand proxy reuses the loose filter's visual shapes and builds its own labels.
-- Every real box (not reserved) can also be taken into a firm grip, whatever its
-- size (objects/sparePartsBox/partsBoxHand.xml): the client copies the box's
-- visual mesh and labels into the proxy (applyCarryVisuals), posed per size by
-- SPARE_PARTS_BOX.HAND_POSE.
-- Labels live in unscaled space to preserve lettering and brand proportions.
-- A landscape label shares one layout across parts/brands. Tier selects its
-- badge artwork; Used leaves that area empty. All lettering remains English.
-- Optional colored logos: images/textures/sparePartsBox/brands/<BRAND>.dds
-- (or .png). Game UI logos use a dark backing so white artwork stays visible.
-- Identity, dimensions and part condition are immutable after creation.
-- The savegame and initial stream share a field list, with detached faults
-- stored on the server until the part is installed again.
-- ADS_ObjectStorage reuses these fields for native pallet storage; issued
-- boxes read that snapshot before their normal initialization and streaming.
-- Shelf display copies read it too, to look like the stored part, but stay
-- samples (isPreview) so they can never be handed over or installed.
-- Clients register real boxes for handover after reading that stream; their
-- loading data initially describes a preview, before the identity arrives.
-- Resource and stress are generated on the server by ADS_Components, once
-- when the box is created or an old save lacks them. Boxed consumables start
-- new (resource 1, stress 0).
-- Lost resource drives per-instance body and label dirt, applied only
-- on load, initial synchronization and label creation. Lettering and logos
-- keep their own materials; no per-frame condition scans are needed.
-- Used cartons show a cut factory seal and hand-applied tape even if the
-- removed part has full resource. The air filter box uses the same artwork.
-- A real box (isPreview false) is the physical package of one part: it
-- fits the vehicle model it was made for (vehicleModel, the network filename
-- of the vehicle XML), its purchase cost lives in ADS_ServiceMaterial, and
-- its size follows the component (SPARE_PARTS_BOX.COMPONENT_SIZES).
-- The reservation is the only mutable state: a running work order holds the
-- box (vehicle uniqueId + work order id), set and cleared by the server and
-- synchronized through the update stream. A reserved box reports itself in
-- use, so it cannot be sold.
-- Removed parts supply their existing resource, stress, defect and faults
-- at creation.
-- isUsed records removal even at full condition; legacy boxes also infer
-- usage from their USED tier or carried wear/stress.
-- Resale delegates to the shared parts price/resource curve. The existing
-- pallet activatable scan offers dealer handover or free local disposal.
-- No ordering, installation or repair rules belong to this physical item.
-- ads_previewPartsBoxes creates free samples for visual checks.

ADS_SparePartsBox = ADS_SparePartsBox or {}
local M = ADS_SparePartsBox
local MOD_DIRECTORY = g_currentModDirectory
local SPEC = "spec_" .. g_currentModName .. ".adsSparePartsBox"
local SAVE_KEY = g_currentModName .. ".adsSparePartsBox"
local LOAD_PARAMETER = "adsSparePartsBox"
M.FILTER_HAND_FILENAME = MOD_DIRECTORY .. "objects/sparePartsBox/looseFilterHand.xml"
M.BOX_HAND_FILENAME = MOD_DIRECTORY .. "objects/sparePartsBox/partsBoxHand.xml"
local PREVIEW_XML_FILES = {
    S = "objects/sparePartsBox/sparePartsBoxS.xml",
    M = "objects/sparePartsBox/sparePartsBox.xml",
    L = "objects/sparePartsBox/sparePartsBoxL.xml"
}
local HYDRAULIC_FILTER_XML = "objects/hydraulicOilFilter/hydraulicOilFilter.xml"
local PART_XML_FILES = {
    oilFilter = "objects/engineOilFilter/engineOilFilter.xml",
    fuelFilter = "objects/fuelFilter/fuelFilter.xml",
    hydraulicOilFilter = HYDRAULIC_FILTER_XML,
    transmissionHydraulicOilFilter = HYDRAULIC_FILTER_XML
}
local FILTER_BODY_PAINT = {
    hydraulicOilFilter = {0.048, 0.158, 0.170},
    transmissionHydraulicOilFilter = {0.143, 0.171, 0.073}
}
local MODEL_NODES = {"visualNode", "collisionNode", "panelTemplate", "logoTemplate", "beltHullNode", "labelSurfaceNode"}
local LABEL_TEXTURES = {
    OEM = "label_oem.dds",
    AFTERMARKET = "label_aftermarket.dds",
    PREMIUM = "label_premium.dds",
    USED = "label_used.dds"
}
local LABEL_ASPECT = 8 / 3
local TEXT_SCALE_X = 0.64
local CHARACTER_SPACING = 0.4
local englishTexts

-- Order and types are shared by save/load and network write/read.
-- Detached faults are saved with the item and omitted from its initial stream.
local STATE_FIELDS = {
    {name = "componentId", type = "STRING", default = ""},
    {name = "vehicleName", type = "STRING", default = ""},
    {name = "brandName", type = "STRING", default = "LIZARD"},
    {name = "isPreview", type = "BOOL", default = true},
    {name = "width", type = "FLOAT", default = 0.45},
    {name = "height", type = "FLOAT", default = 0.35},
    {name = "length", type = "FLOAT", default = 0.30},
    {name = "mass", type = "FLOAT", default = 8},
    {name = "tier", type = "STRING", default = "OEM"},
    -- Older savegames load the default (fits no vehicle).
    {name = "vehicleModel", type = "STRING", default = ""},
    -- -1 marks missing condition, initialized only by the server after load.
    {name = "resource", type = "FLOAT", default = -1},
    {name = "stress", type = "FLOAT", default = -1},
    {name = "isUsed", type = "BOOL", default = false},
    {name = "defect", type = "BOOL", default = false, serverOnly = true},
    {name = "breakdowns", type = "STRING", default = "", serverOnly = true},
    -- Only the diagnosed result is public. The raw defect remains server-side.
    {name = "defectRevealed", type = "BOOL", default = false}
}
local RESERVED_VEHICLE_KEY = "#reservedVehicle"
local RESERVED_ORDER_KEY = "#reservedOrder"
-- Saves written before 08.10.2026 repeated the specialization key: the game
-- already passes it to saveToXMLFile. They are still read from there.
local LEGACY_SAVE_KEY = SAVE_KEY .. "." .. SAVE_KEY

local function getConfig()
    return ADS_Config.SPARE_PARTS_BOX
end

local function finiteNumber(value, fallback, minimum, maximum)
    value = tonumber(value)
    if value == nil or value ~= value or value == math.huge or value == -math.huge then
        value = fallback
    end
    return math.clamp(value, minimum, maximum)
end

local function normalizePartCondition(value)
    value = tonumber(value)
    if value == nil or value ~= value or value == math.huge or value == -math.huge or value < 0 then
        return -1
    end
    return math.min(value, 1)
end

local function normalizeState(values)
    local state = {}
    local config = getConfig()
    for _, field in ipairs(STATE_FIELDS) do
        local value
        if values ~= nil then
            value = values[field.name]
        end
        if field.type == "STRING" then
            state[field.name] = type(value) == "string" and value or field.default
        elseif field.type == "BOOL" then
            state[field.name] = value == nil and field.default or value == true
        elseif field.name == "resource" or field.name == "stress" then
            state[field.name] = normalizePartCondition(value)
        else
            local isMass = field.name == "mass"
            state[field.name] = finiteNumber(value, field.default,
                isMass and config.MIN_MASS_KG or config.MIN_DIMENSION,
                isMass and config.MAX_MASS_KG or config.MAX_DIMENSION)
        end
    end
    state.tier = string.upper(state.tier)
    if LABEL_TEXTURES[state.tier] == nil or ADS_Config.COMPONENTS.PART_TIERS[state.tier] == nil then
        state.tier = "OEM"
    end
    return state
end

local function initializePartCondition(state)
    if state.resource ~= -1 and state.stress ~= -1 then
        return
    end
    local definition = ADS_Components.getComponentDefinition(state.componentId)
    local initial = definition ~= nil and ADS_Components.createInitialPartState(state.tier)
        or {resource = 1, stress = 0}
    -- Partial saves retain every valid value; only missing fields are filled.
    if state.resource == -1 then state.resource = initial.resource end
    if state.stress == -1 then state.stress = initial.stress end
end

local function readState(readValue, isStream)
    local values = {}
    for _, field in ipairs(STATE_FIELDS) do
        if not isStream or not field.serverOnly then
            values[field.name] = readValue(field)
        end
    end
    return normalizeState(values)
end

local function writeState(state, writeValue, isStream)
    for _, field in ipairs(STATE_FIELDS) do
        if not isStream or not field.serverOnly then
            writeValue(field, state[field.name])
        end
    end
end

-- A reservation names both the vehicle and its work order, or neither.
local function normalizeReservation(vehicleId, workOrderId)
    workOrderId = math.floor(tonumber(workOrderId) or 0)
    if type(vehicleId) ~= "string" or vehicleId == "" or workOrderId <= 0 then
        return {vehicleId = "", workOrderId = 0}
    end
    return {vehicleId = vehicleId, workOrderId = workOrderId}
end

-- The labels stay English; the in-game info box follows the game language.
local function getLocalizedText(key)
    local text = g_i18n ~= nil and g_i18n:getText(key) or nil
    if text == nil or text == "" then
        return key
    end
    return text
end

-- The preview deliberately uses English labels, regardless of game language.
-- Reuse existing component names rather than maintain a second naming table.
local function getEnglishText(key)
    if englishTexts == nil then
        englishTexts = {}
        local xmlFile = XMLFile.loadIfExists("adsPartsBoxEnglish", MOD_DIRECTORY .. "translations/l10n_en.xml")
        if xmlFile ~= nil then
            xmlFile:iterate("l10n.texts.text", function(_, textKey)
                local name = xmlFile:getString(textKey .. "#name")
                if name ~= nil then
                    englishTexts[name] = xmlFile:getString(textKey .. "#text")
                end
            end)
            xmlFile:delete()
        end
    end
    return englishTexts[key] or key
end

-- Item name of a part id: a component, or a consumable boxed like a part
-- (SPARE_PARTS_BOX.CONSUMABLE_PARTS, e.g. filters); nil for an unknown id.
local function getPartIdNameKey(partId)
    local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition(partId) or nil
    if definition ~= nil then
        return definition.name
    end
    for _, part in ipairs(getConfig().CONSUMABLE_PARTS or {}) do
        if part.id == partId then
            return part.nameKey
        end
    end
    return nil
end

local function getPartNameKey(state)
    return getPartIdNameKey(state.componentId) or "ads_spare_parts_box_name"
end

local function getPartName(state)
    return getEnglishText(getPartNameKey(state))
end

-- ==========================================================
--                       REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.initSpecialization()
    local schema = Vehicle.xmlSchema
    local key = "vehicle.adsSparePartsBox"
    schema:setXMLSpecializationType("ADS_SparePartsBox")
    for _, field in ipairs(MODEL_NODES) do
        schema:register(XMLValueType.NODE_INDEX, key .. "#" .. field, "Box " .. field)
    end
    schema:register(XMLValueType.VECTOR_3, key .. "#sourceSize", "Source mesh width, height and length [m]")
    schema:register(XMLValueType.VECTOR_3, key .. "#physicalSize", "Baked collider width, height and length [m]")
    schema:register(XMLValueType.FLOAT, key .. "#labelRadius", "Radius of cylindrical lettering [m]")
    schema:setXMLSpecializationType()
    for _, field in ipairs(STATE_FIELDS) do
        Vehicle.xmlSchemaSavegame:register(XMLValueType[field.type],
            "vehicles.vehicle(?)." .. SAVE_KEY .. "#" .. field.name, "Box " .. field.name)
        Vehicle.xmlSchemaSavegame:register(XMLValueType[field.type],
            "vehicles.vehicle(?)." .. LEGACY_SAVE_KEY .. "#" .. field.name, "Box " .. field.name .. " (legacy path)")
    end
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING,
        "vehicles.vehicle(?)." .. SAVE_KEY .. RESERVED_VEHICLE_KEY, "uniqueId of the vehicle whose work order holds the box")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT,
        "vehicles.vehicle(?)." .. SAVE_KEY .. RESERVED_ORDER_KEY, "Work order id that holds the box")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING,
        "vehicles.vehicle(?)." .. LEGACY_SAVE_KEY .. RESERVED_VEHICLE_KEY, "Reserving vehicle (legacy path)")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT,
        "vehicles.vehicle(?)." .. LEGACY_SAVE_KEY .. RESERVED_ORDER_KEY, "Reserving work order (legacy path)")
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onDelete", "onUpdate", "saveToXMLFile", "onWriteStream", "onReadStream",
        "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    for _, name in ipairs({"getName", "showInfo", "getMeshNodes", "getIsInUse", "getSellPrice"}) do
        SpecializationUtil.registerOverwrittenFunction(vehicleType, name, M[name])
    end
end

-- ==========================================================
--                        PHYSICAL SIZE
-- ==========================================================

local function applyGeometry(vehicle)
    local spec = vehicle[SPEC]
    local state, source = spec.state, spec.sourceSize
    local component = vehicle.components[1]
    -- The XML filename selects a baked body. Saved or streamed dimensions can
    -- never make the label/visual disagree with that body's actual geometry.
    state.width, state.height, state.length = unpack(spec.physicalSize)
    setScale(spec.visualNode, state.width / source[1], state.height / source[2], state.length / source[3])
    setTranslation(spec.visualNode, 0, 0, 0)
    -- The baked XML mass is the physical floor of this size: boxes saved
    -- with the former 2 / 8 kg were too light for stable physics.
    if spec.minPhysicsMass == nil then
        spec.minPhysicsMass = component.defaultMass or 0
    end
    component.defaultMass = math.max(state.mass / 1000, spec.minPhysicsMass)
    if component.mrDefaultMass ~= nil then
        component.mrDefaultMass = component.defaultMass
    end
    setMass(component.node, component.defaultMass)
    if vehicle.isServer then
        setCenterOfMass(component.node, 0, state.height * 0.5, 0)
    end
    vehicle.size.width, vehicle.size.height, vehicle.size.length = state.width, state.height, state.length
    if vehicle.setMassDirty ~= nil then
        vehicle:setMassDirty()
    end
end

-- ==========================================================
--                     CONDITION VISUALS
-- ==========================================================

local CONDITION_SHADER_PARAMETER = "scratches_dirt_snow_wetness"
local CARTON_TEXTURES = MOD_DIRECTORY .. "images/textures/airFilterBox/"

local function hasUsedPart(state)
    if state == nil then return false end
    local resource, stress = tonumber(state.resource), tonumber(state.stress)
    return state.isUsed == true or state.tier == "USED"
        or (resource ~= nil and resource >= 0 and resource < 1)
        or (stress ~= nil and stress > 0)
end

-- Only change the body's diffuse map. Keep its normal and dirt maps, and
-- leave the shared factory material on other boxes untouched.
function M.setCartonSeal(node, resealed)
    local texture = resealed and "airFilterBox_resealed_diffuse.dds" or "airFilterBox_diffuse.dds"
    local material = setMaterialDiffuseMapFromFile(getMaterial(node, 0), CARTON_TEXTURES .. texture, true, true, false)
    if material ~= nil and material ~= 0 then
        setMaterial(node, material, 0)
    end
end

local function applyConditionVisuals(spec)
    if ADS_Utils.isHeadlessServer() then return end
    local paint = FILTER_BODY_PAINT[spec.state.componentId]
    if spec.labelRadius ~= nil and paint ~= nil then
        -- The shared hydraulic filter's first material slot is its enamel shell.
        setShaderParameter(spec.visualNode, "colorScale", paint[1], paint[2], paint[3], nil, false, 0)
    end
    local settings = getConfig().VISUALS
    if settings == nil then
        return
    end
    if spec.labelRadius == nil then
        local resealed = settings.ENABLED and hasUsedPart(spec.state)
        if (spec.resealed == true) ~= resealed then
            M.setCartonSeal(spec.visualNode, resealed)
            spec.resealed = resealed
        end
    end
    -- A joining client has no condition until the initial stream arrives.
    local resource = spec.state.resource < 0 and 1 or spec.state.resource
    local amount = settings.ENABLED
        and math.clamp((1 - resource) ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE, 0, 1) or 0
    local color = settings.DIRT_COLOR
    local function applyToNode(node, dirt)
        if node == nil or node == 0 or not getHasShaderParameter(node, CONDITION_SHADER_PARAMETER) then
            return
        end
        -- Shape overrides keep other boxes and the shared templates clean.
        setShaderParameter(node, CONDITION_SHADER_PARAMETER, 0, dirt, 0, 0, false)
        setShaderParameter(node, "dirtColor", color[1], color[2], color[3], nil, false)
    end
    applyToNode(spec.visualNode, amount)
    applyToNode(spec.labelSurfaceNode, amount * settings.LABEL_DIRT_SCALE)
    for _, node in ipairs(spec.conditionLabelNodes or {}) do
        applyToNode(node, amount * settings.LABEL_DIRT_SCALE)
    end
end

-- ==========================================================
--                       DYNAMIC LABELS
-- ==========================================================

local LABEL_CLIP_DISTANCE = 25
local LABEL_LAYERS = {PANEL = 1, BACKING = 2, LOGO = 3, TEXT = 3}
local LABEL_BACKING_OFFSET = 0.001
local LABEL_CONTENT_OFFSET = 0.002
local TIER_TEXT_COLOR = {1, 1, 1, 1}
local TIER_TEXT_EMISSION = 0.5

local function getLabelFont()
    local base = g_materialManager ~= nil and g_materialManager:getFontMaterial("GENERIC_BOLD") or nil
    if base == nil or base.characterShape == nil then
        return nil
    end
    return base
end

local function createGroup(parent, name, x, y, z)
    local node = createTransformGroup(name)
    link(parent, node)
    setTranslation(node, x, y, z)
    return node
end

local function createPlane(parent, font, material, width, height, decalLayer)
    local node = font:getClonedShape(parent, false)
    -- The font's template is offset in its resource scene.
    setTranslation(node, 0, 0, 0)
    setRotation(node, 0, 0, 0)
    setMaterial(node, material, 0)
    setScale(node, width, height, 1)
    setVisibility(node, true)
    setShapeCastShadowmap(node, false)
    -- The I3D paper/brand templates use cutout alpha, so depth resolves
    -- overlap instead of camera-distance sorting of transparent shapes.
    -- Explicit decal layers also replace the layer inherited from the font.
    setShapeDecalLayer(node, decalLayer)
    setClipDistance(node, LABEL_CLIP_DISTANCE)
    return node
end

-- Split by UTF-8 characters so an ellipsis never cuts a Cyrillic byte pair.
local function shortenText(text, maximum)
    if utf8Strlen(text) <= maximum then
        return text
    end
    return utf8Substr(text, 0, maximum - 3) .. "..."
end

-- Use the alphabet font's advances, including its spacing, to fit a line.
-- Screen-font measurements do not match CharacterLine's 3D alphabet geometry.
local function getTextWidthRatio(font, text)
    local width = 0
    for i = 0, utf8Strlen(text) - 1 do
        local data = font.characterToCharacterData[utf8Substr(text, i, 1)]
        local spacingX, spacingY, realSpacingX = font.spacingX, font.spacingY, font.spacingX
        if data ~= nil then
            spacingX = data.spacingX or spacingX
            spacingY = data.spacingY or spacingY
            realSpacingX = data.realSpacingX or spacingY
        end
        width = width + (1 - 2 * spacingX) / (1 - 2 * spacingY) * TEXT_SCALE_X
            + font.charToCharSpace * CHARACTER_SPACING * spacingX / realSpacingX
    end
    return math.max(width, 0.001)
end

local function createText(parent, font, text, x, y, width, height, color, centered, emissiveScale)
    text = shortenText(text or "", 48)
    local count = utf8Strlen(text)
    if count == 0 then
        return
    end
    local holder = createGroup(parent, "labelText", x, y, LABEL_CONTENT_OFFSET)
    local line = CharacterLine.new(holder, font, count)
    line:setUseNormalMap(false)
    -- GENERIC_BOLD has a grey diffuse material; colorScale alone cannot make
    -- white ink bright. Only the badge uses the alphabet shader's emission.
    line:setColor(color or {0.015, 0.018, 0.018, 1}, nil, emissiveScale or 0)
    line:setDecalLayer(LABEL_LAYERS.TEXT)
    for _, character in ipairs(line.characters) do
        setClipDistance(character, LABEL_CLIP_DISTANCE)
    end
    line:setTextAlignment(centered and RenderText.ALIGN_CENTER or RenderText.ALIGN_LEFT)
    line:setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    line:setCharacterSpacing(CHARACTER_SPACING)
    line:setSizeAndScale(math.min(height, width / getTextWidthRatio(font, text)), TEXT_SCALE_X, 1)
    line:setText(text)
    return line
end

local function createCurvedText(face, font, text, height, size, radius, color, emission)
    local line = createText(face, font, text, 0, height, radius * 1.85, size, color, true, emission)
    if line == nil then return end
    local offsetX, offsetY = getTranslation(line.rootNode)
    setTranslation(line.rootNode, 0, offsetY, 0)
    -- CharacterLine has already fitted and centered the line. Bend the
    -- glyph centers around the can and keep each plane tangent to the sleeve.
    for _, glyph in ipairs(line.characters) do
        local x, y = getTranslation(glyph)
        local angle = (x + offsetX) / radius
        setTranslation(glyph, radius * math.sin(angle), y, radius * math.cos(angle) - LABEL_CONTENT_OFFSET)
        setRotation(glyph, 0, angle, 0)
    end
end

local function getLabelMaterial(spec)
    return setMaterialDiffuseMapFromFile(getMaterial(spec.panelTemplate, 0),
        MOD_DIRECTORY .. "images/textures/sparePartsBox/" .. LABEL_TEXTURES[spec.state.tier], true, true, false)
end

local function buildFilterLabels(spec, font)
    local state, radius = spec.state, spec.labelRadius
    local title = string.upper(getPartName(state))
    local model = string.upper(state.vehicleName)
    local badgeMaterial, tier
    if state.tier ~= "USED" then
        badgeMaterial = getLabelMaterial(spec)
        tier = string.upper(getEnglishText("ads_spec_part_types_" .. string.lower(state.tier)))
    end
    for _, rotation in ipairs({0, math.pi}) do
        local face = createGroup(spec.labelRoot, "filterLabel", 0, 0, 0)
        setRotation(face, 0, rotation, 0)
        createCurvedText(face, font, title, state.height * 0.69, 0.017, radius)
        createCurvedText(face, font, model, state.height * 0.525, 0.012, radius)
        if badgeMaterial ~= nil then
            local badgeHeight = state.height * 0.39
            local badge = clone(spec.panelTemplate, false, false, false)
            link(face, badge)
            setTranslation(badge, 0, badgeHeight, 0)
            setMaterial(badge, badgeMaterial, 0)
            setVisibility(badge, true)
            spec.conditionLabelNodes[#spec.conditionLabelNodes + 1] = badge
            createCurvedText(face, font, tier, badgeHeight, 0.008, radius + 0.001, TIER_TEXT_COLOR, TIER_TEXT_EMISSION)
        end
    end
end

local function updateHandLabels(spec, font)
    local hand = spec.handVisuals
    if hand == nil or hand.tool.isDeleted then return end
    if hand.labelRoot ~= nil then delete(hand.labelRoot) end
    hand.state = spec.state
    hand.conditionLabelNodes = {}
    hand.labelRoot = createGroup(hand.root, "filterLabels", 0, 0, 0)
    buildFilterLabels(hand, font)
    applyConditionVisuals(hand)
end

function M.applyHandVisuals(filter, handTool, gripNode)
    if not handTool.isClient or not M.isLooseFilter(filter) then return end
    local spec = filter[SPEC]
    if spec.handVisuals ~= nil and spec.handVisuals.tool == handTool then return end

    -- clone includes the visual's sleeve child, but no collision or belt nodes.
    local visual = clone(spec.visualNode, false, false, false)
    if visual == nil or visual == 0 then return end
    local root = createGroup(gripNode, "heldFilter", 0, -spec.state.height * 0.5, 0)
    link(root, visual)
    spec.handVisuals = {tool = handTool, root = root, visualNode = visual, labelSurfaceNode = getChildAt(visual, 0),
        panelTemplate = spec.panelTemplate, labelRadius = spec.labelRadius, state = spec.state}
    local font = getLabelFont()
    if font ~= nil then
        updateHandLabels(spec, font)
    else
        applyConditionVisuals(spec.handVisuals)
    end
end

function M.clearHandVisuals(filter, handTool)
    if not M.isLooseFilter(filter) then return end
    local spec = filter[SPEC]
    if spec.handVisuals ~= nil and spec.handVisuals.tool == handTool then
        delete(spec.handVisuals.root)
        spec.handVisuals = nil
    end
end

--- Size name (S, M or L) of a box: the size profile its dimensions fit.
function M.getSizeName(state)
    local sizes = getConfig().PREVIEW_SIZES
    for _, sizeName in ipairs({"S", "M", "L"}) do
        local profile = sizes[sizeName]
        if profile ~= nil and state ~= nil and (tonumber(state.width) or math.huge) <= profile.width + 0.005
            and (tonumber(state.height) or math.huge) <= profile.height + 0.005
            and (tonumber(state.length) or math.huge) <= profile.length + 0.005 then
            return sizeName
        end
    end
    return "L"
end

--- Client: a copy of a parts box's mesh and labels under the firm-grip proxy's carry node.
--- The copy hangs with its top at the hand; HAND_POSE of its size moves and turns it.
function M.applyCarryVisuals(box, handTool, gripNode)
    if not handTool.isClient or ADS_Utils.isHeadlessServer() or not M.isBox(box) or M.isLooseFilter(box) then return end
    local spec = box[SPEC]
    if spec.carryVisuals ~= nil and spec.carryVisuals.tool == handTool then return end
    M.clearCarryVisuals(box, spec.carryVisuals ~= nil and spec.carryVisuals.tool or nil)

    local state = spec.state
    local pose = (getConfig().HAND_POSE or {})[M.getSizeName(state)] or {}
    local offset, rotation = pose.OFFSET or {0, 0, 0}, pose.ROTATION or {0, 0, 0}
    local root = createGroup(gripNode, "heldBoxPose", offset[1], offset[2], offset[3])
    setRotation(root, math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3]))
    local body = createGroup(root, "heldBox", 0, -state.height, 0)
    -- clone copies the scaled visual; the labels are already laid out in the box's own space.
    for _, node in ipairs({spec.visualNode, spec.labelRoot}) do
        if node ~= nil and node ~= 0 then
            local copy = clone(node, false, false, false)
            if copy ~= nil and copy ~= 0 then
                link(body, copy)
                setVisibility(copy, true)
            end
        end
    end
    spec.carryVisuals = {tool = handTool, root = root, gripNode = gripNode}
end

function M.clearCarryVisuals(box, handTool)
    if not M.isBox(box) then return end
    local spec = box[SPEC]
    if spec.carryVisuals ~= nil and (handTool == nil or spec.carryVisuals.tool == handTool) then
        if entityExists(spec.carryVisuals.root) then delete(spec.carryVisuals.root) end
        spec.carryVisuals = nil
    end
end

local function createPartTitle(face, font, title, width, height)
    title = string.upper(shortenText(title, 48))
    local availableWidth, titleHeight = width * 0.60, height * 0.45
    local singleSize = math.min(titleHeight, availableWidth / getTextWidthRatio(font, title))
    local splitAt, splitWidth
    -- Choose a balanced two-line wrap only when it makes the title larger.
    for position in string.gmatch(title, "() ") do
        local widest = math.max(getTextWidthRatio(font, string.sub(title, 1, position - 1)),
            getTextWidthRatio(font, string.sub(title, position + 1)))
        if splitWidth == nil or widest < splitWidth then
            splitAt, splitWidth = position, widest
        end
    end
    local doubleSize = splitWidth ~= nil and math.min(height * 0.235, availableWidth / splitWidth) or 0
    if doubleSize > singleSize * 1.1 then
        createText(face, font, string.sub(title, 1, splitAt - 1), -width * 0.445, height * 0.305,
            availableWidth, doubleSize)
        createText(face, font, string.sub(title, splitAt + 1), -width * 0.445, height * 0.045,
            availableWidth, doubleSize)
    else
        createText(face, font, title, -width * 0.445, height * 0.18, availableWidth, titleHeight)
    end
end

local function getBrandImage(state, brand)
    local path = MOD_DIRECTORY .. "images/textures/sparePartsBox/brands/" .. state.brandName
    for _, extension in ipairs({".dds", ".png"}) do
        if textureFileExists(path .. extension) then
            return path .. extension, false
        end
    end
    if brand ~= nil and brand.image ~= nil and textureFileExists(brand.image) then
        return brand.image, true
    end
    return nil, false
end

local function buildLabels(vehicle)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() then
        return true
    end
    local spec, font = vehicle[SPEC], getLabelFont()
    if font == nil then
        return false
    end
    if spec.labelRoot ~= nil then
        delete(spec.labelRoot)
    end
    local state = spec.state
    spec.conditionLabelNodes = {}
    spec.labelRoot = createGroup(vehicle.components[1].node, "partsLabels", 0, 0, 0)
    if spec.labelRadius ~= nil then
        buildFilterLabels(spec, font)
        applyConditionVisuals(spec)
        updateHandLabels(spec, font)
        return true
    end
    local width = state.width * 0.90
    local height = width / LABEL_ASPECT
    local panelMaterial = getLabelMaterial(spec)
    local brand = g_brandManager ~= nil and g_brandManager:getBrandByName(state.brandName) or nil
    local logoImage, needsBacking = getBrandImage(state, brand)
    local logoMaterial, backingMaterial
    if logoImage ~= nil then
        logoMaterial = setMaterialDiffuseMapFromFile(getMaterial(spec.logoTemplate, 0), logoImage, true, true, false)
        if needsBacking then
            backingMaterial = setMaterialDiffuseMapFromFile(getMaterial(spec.logoTemplate, 0),
                MOD_DIRECTORY .. "images/textures/sparePartsBox/logo_backing.dds", true, true, false)
        end
    end
    for _, side in ipairs({1, -1}) do
        local face = createGroup(spec.labelRoot, "labelFace", 0, state.height * 0.53,
            side * (state.length * 0.5 + 0.001))
        setRotation(face, 0, side == 1 and 0 or math.pi, 0)
        local panel = createPlane(face, font, panelMaterial, width, height, LABEL_LAYERS.PANEL)
        spec.conditionLabelNodes[#spec.conditionLabelNodes + 1] = panel
        if logoMaterial ~= nil then
            if backingMaterial ~= nil then
                -- Keep a full millimetre between surfaces as well as ordering
                -- their decal layers; submillimetre gaps lose depth precision.
                local backing = createGroup(face, "brandBacking", width * 0.35, height * 0.18, LABEL_BACKING_OFFSET)
                createPlane(backing, font, backingMaterial, width * 0.26, height * 0.50, LABEL_LAYERS.BACKING)
            end
            local logoHeight = math.min(height * 0.44, width * 0.115)
            local holder = createGroup(face, "brandLogo", width * 0.35, height * 0.18, LABEL_CONTENT_OFFSET)
            createPlane(holder, font, logoMaterial, logoHeight * 2, logoHeight, LABEL_LAYERS.LOGO)
        else
            createText(face, font, brand ~= nil and brand.title or state.brandName,
                width * 0.35, height * 0.18, width * 0.25, height * 0.20, nil, true)
        end
        createPartTitle(face, font, getPartName(state), width, height)
        createText(face, font, getEnglishText("ads_spare_parts_for_model"), -width * 0.445,
            -height * 0.205, width * 0.60, height * 0.075, {0.10, 0.11, 0.12, 1})
        createText(face, font, string.upper(state.vehicleName), -width * 0.445,
            -height * 0.36, width * 0.60, height * 0.18)
        if state.tier ~= "USED" then
            createText(face, font, string.upper(getEnglishText("ads_spec_part_types_" .. string.lower(state.tier))),
                width * 0.35, -height * 0.325, width * 0.225, height * 0.205, TIER_TEXT_COLOR, true, TIER_TEXT_EMISSION)
        end
    end
    applyConditionVisuals(spec)
    -- A joining player can receive the grip before the box's initial state.
    -- Refresh its clone once the final body material and labels are ready.
    local carry = spec.carryVisuals
    if carry ~= nil and not carry.tool.isDeleted then
        M.clearCarryVisuals(vehicle, carry.tool)
        M.applyCarryVisuals(vehicle, carry.tool, carry.gripNode)
    end
    return true
end

-- ==========================================================
--                     LIFECYCLE AND STATE
-- ==========================================================

local function updateHandoverRegistration(box)
    if ADS_OilBarrels == nil then return end
    if box[SPEC].state.isPreview then
        ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, box)
    else
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, box)
    end
end

function M:onLoad(savegame)
    if ADS_ObjectStorage ~= nil then savegame = ADS_ObjectStorage.getSavegame(self, savegame) end
    local spec = self[SPEC]
    for _, field in ipairs(MODEL_NODES) do
        spec[field] = self.xmlFile:getValue("vehicle.adsSparePartsBox#" .. field, nil, self.components, self.i3dMappings)
    end
    -- XML VECTOR_3 values are returned as three numbers, not as a table.
    spec.sourceSize = {self.xmlFile:getValue("vehicle.adsSparePartsBox#sourceSize")}
    spec.physicalSize = {self.xmlFile:getValue("vehicle.adsSparePartsBox#physicalSize")}
    spec.labelRadius = self.xmlFile:getValue("vehicle.adsSparePartsBox#labelRadius")
    local initialState = self.vehicleLoadingData ~= nil
        and self.vehicleLoadingData:getCustomParameter(LOAD_PARAMETER) or nil
    spec.state = normalizeState(initialState)
    spec.reservation = normalizeReservation(nil, nil)
    if savegame ~= nil then
        local key = savegame.key .. "." .. SAVE_KEY
        local xmlFile = savegame.xmlFile
        if xmlFile.hasProperty ~= nil and not xmlFile:hasProperty(key .. "#componentId")
            and xmlFile:hasProperty(savegame.key .. "." .. LEGACY_SAVE_KEY .. "#componentId") then
            key = savegame.key .. "." .. LEGACY_SAVE_KEY
        end
        spec.state = readState(function(field)
            return savegame.xmlFile:getValue(key .. "#" .. field.name, field.default)
        end)
        spec.reservation = normalizeReservation(
            savegame.xmlFile:getValue(key .. RESERVED_VEHICLE_KEY),
            savegame.xmlFile:getValue(key .. RESERVED_ORDER_KEY)
        )
    end
    spec.isStorageDisplay = ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
        and ADS_ObjectStorage.isDisplayCopy(self)
    if spec.isStorageDisplay then
        spec.state.isPreview = true
        spec.reservation = normalizeReservation(nil, nil)
    end
    if self.isServer then
        initializePartCondition(spec.state)
    end
    spec.dirtyFlag = self.getNextDirtyFlag ~= nil and self:getNextDirtyFlag() or 0
    applyGeometry(self)
    if self.isClient then applyConditionVisuals(spec) end
    spec.labelsPending = self.isClient
end

function M:onLoadFinished(savegame)
    self[SPEC].labelsPending = not buildLabels(self)
    updateHandoverRegistration(self)
end

function M:onDelete()
    if ADS_OilBarrels ~= nil then ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self) end
end

-- Only runs while the deferred labels wait for the font material; the
-- specialization does no periodic work after that.
function M:onUpdate(dt)
    if self[SPEC].labelsPending then
        self[SPEC].labelsPending = not buildLabels(self)
    end
end

-- key is already the specialization key (vehicles.vehicle(i).<SAVE_KEY>).
function M:saveToXMLFile(xmlFile, key, usedModNames)
    local spec = self[SPEC]
    writeState(spec.state, function(field, value)
        xmlFile:setValue(key .. "#" .. field.name, value)
    end)
    if spec.reservation.vehicleId ~= "" then
        xmlFile:setValue(key .. RESERVED_VEHICLE_KEY, spec.reservation.vehicleId)
        xmlFile:setValue(key .. RESERVED_ORDER_KEY, spec.reservation.workOrderId)
    end
end

local function writeReservation(spec, streamId)
    streamWriteString(streamId, spec.reservation.vehicleId)
    streamWriteInt32(streamId, spec.reservation.workOrderId)
end

local function readReservation(streamId)
    local vehicleId = streamReadString(streamId)
    return normalizeReservation(vehicleId, streamReadInt32(streamId))
end

function M:onWriteStream(streamId, connection)
    writeState(self[SPEC].state, function(field, value)
        if field.type == "STRING" then
            streamWriteString(streamId, value)
        elseif field.type == "BOOL" then
            streamWriteBool(streamId, value)
        else
            streamWriteFloat32(streamId, value)
        end
    end, true)
    writeReservation(self[SPEC], streamId)
end

function M:onReadStream(streamId, connection)
    self[SPEC].state = readState(function(field)
        if field.type == "STRING" then
            return streamReadString(streamId)
        elseif field.type == "BOOL" then
            return streamReadBool(streamId)
        end
        return streamReadFloat32(streamId)
    end, true)
    self[SPEC].reservation = readReservation(streamId)
    updateHandoverRegistration(self)
    applyGeometry(self)
    if self.isClient then applyConditionVisuals(self[SPEC]) end
    self[SPEC].labelsPending = not buildLabels(self)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        writeReservation(spec, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end
    if streamReadBool(streamId) then
        self[SPEC].reservation = readReservation(streamId)
    end
end

function M:getName(superFunc)
    return getLocalizedText(getPartNameKey(self[SPEC].state))
end

function M:showInfo(superFunc, box)
    superFunc(self, box)
    local spec = self[SPEC]
    local state = spec.state
    box:addLine(getLocalizedText("ads_spare_parts_for_vehicle"), state.vehicleName)
    box:addLine(getLocalizedText("ads_spare_parts_quality"),
        getLocalizedText("ads_spec_part_types_" .. string.lower(state.tier)))
    if not state.isPreview then
        box:addLine(getLocalizedText("ads_part_info_status"),
            getLocalizedText(M.isUsed(self) and "ads_wrench_part_used" or "ads_wrench_part_new"))
        local resource = tonumber(state.resource)
        if resource == nil or resource < 0 then
            resource = 1.0
        end
        local conditionText = ADS_Utils ~= nil and ADS_Utils.formatCondition ~= nil
            and ADS_Utils.formatCondition(resource, false)
            or getLocalizedText("ads_spec_state_unknown")
        if state.defectRevealed then
            conditionText = conditionText .. " · " .. getLocalizedText("ads_ws_component_status_defect")
        end
        box:addLine(getLocalizedText("ads_part_info_condition"), conditionText)
    end
    if state.isPreview and not spec.isStorageDisplay then
        box:addLine(getLocalizedText("ads_spare_parts_box_name"), getLocalizedText("ads_spare_parts_sample"))
    elseif spec.reservation.vehicleId ~= "" then
        box:addLine(getLocalizedText("ads_spare_parts_reserved"),
            string.format(getLocalizedText("ads_spare_parts_reserved_order"), spec.reservation.workOrderId))
    end
end

--- Tension belts need CPU mesh data, which a cooked collider no longer has
--- in the game. Each box size and filter body ships a simplified belt outline.
function M:getMeshNodes(superFunc)
    local spec = self[SPEC]
    return {spec.beltHullNode or spec.collisionNode}
end

--- A reserved box belongs to a running work order: reporting it in use makes
--- the server refuse to sell it (SellVehicleEvent checks getIsInUse).
function M:getIsInUse(superFunc, connection)
    if M.isReserved(self) or M.isHeld(self) then
        return true
    end
    return superFunc(self, connection)
end

--- The dealer and vanilla sale use the same resource-based residual value.
function M:getSellPrice(superFunc)
    local info = ADS_PartsShop ~= nil and ADS_PartsShop.getResaleInfo ~= nil and ADS_PartsShop.getResaleInfo(self) or nil
    return info ~= nil and info.value or 0
end

-- ==========================================================
--                     PARTS AND RESERVATION
-- ==========================================================

--- Compatibility key of a vehicle model: the network filename of its XML,
--- stable across installations and savegames.
function M.getVehicleModelKey(vehicle)
    local filename = vehicle ~= nil and vehicle.configFileName or nil
    if type(filename) ~= "string" or filename == "" then
        return ""
    end
    if NetworkUtil ~= nil and NetworkUtil.convertToNetworkFilename ~= nil then
        return NetworkUtil.convertToNetworkFilename(filename)
    end
    return filename
end

--- Box size (S, M or L) of a real part of a component.
function M.getComponentSizeName(componentId)
    local config = getConfig()
    local sizeName = (config.COMPONENT_SIZES or {})[componentId] or config.DEFAULT_SIZE or "M"
    return config.PREVIEW_SIZES[sizeName] ~= nil and sizeName or "M"
end

--- XML filename of the physical item spawned for a sold component or filter.
function M.getSpawnFilename(componentId)
    local sizeName = M.getComponentSizeName(componentId)
    local relative = PART_XML_FILES[componentId] or PREVIEW_XML_FILES[sizeName]
    return relative ~= nil and (MOD_DIRECTORY .. relative) or nil
end

function M.isBox(object)
    return type(object) == "table" and object[SPEC] ~= nil and object[SPEC].state ~= nil
end

function M.isLooseFilter(object)
    return M.isBox(object) and not object.isDeleted and object[SPEC].labelRadius ~= nil
end

function M.isHeld(object)
    return M.isBox(object) and not object.isDeleted and ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil
        and ADS_Canisters.isParked(object)
end

--- A real filter or parts box of any size, not reserved by a work order, goes into a firm grip.
function M.isGrippable(object)
    return M.isBox(object) and not object.isDeleted and not object[SPEC].state.isPreview
        and not M.isReserved(object)
end

--- Hand proxy XML of a grippable box: the loose filter's own, or the parts box one.
function M.getHandToolFilename(object)
    if M.isLooseFilter(object) then return M.FILTER_HAND_FILENAME end
    if M.isBox(object) then return M.BOX_HAND_FILENAME end
end

--- The immutable identity and part condition of a box
--- (componentId, tier, vehicleModel, resource, stress, ...).
--- The returned table is shared and must not be changed.
function M.getState(box)
    return M.isBox(box) and box[SPEC].state or nil
end

--- Usage is independent of OEM/AFTERMARKET/PREMIUM quality. Older boxes
--- lack the flag, but their carried condition still identifies worn parts.
function M.isUsed(box)
    return hasUsedPart(M.getState(box))
end

--- Whether a real box holds a part of the component for this vehicle's
--- model; tier (OEM, AFTERMARKET, PREMIUM, USED) is checked when given.
-- A box kept in a tri-wall pallet is parked but can still serve a work
-- order: the order takes it out of the pallet before reserving it
-- (ADS_PlayerWorkshop only offers it within the pallet's supply radius).
local function isInPartsPallet(box)
    local container = ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getStoredContainer ~= nil
        and ADS_VehicleToolBox.getStoredContainer(box) or nil
    return container ~= nil and ADS_TriWallPallet ~= nil and ADS_TriWallPallet.isPallet(container)
end

function M.isCompatible(box, vehicle, componentId, tier)
    local state = M.getState(box)
    if state == nil or state.isPreview or state.componentId ~= componentId
        or (M.isHeld(box) and not isInPartsPallet(box)) then
        return false
    end
    local modelKey = M.getVehicleModelKey(vehicle)
    if modelKey == "" or state.vehicleModel ~= modelKey then
        return false
    end
    return tier == nil or state.tier == string.upper(tier)
end

--- The work order holding the box: vehicle uniqueId and work order id, or
--- nil for a free box.
function M.getReservation(box)
    if not M.isBox(box) or box[SPEC].reservation.vehicleId == "" then
        return nil
    end
    return box[SPEC].reservation.vehicleId, box[SPEC].reservation.workOrderId
end

function M.isReserved(box)
    return M.getReservation(box) ~= nil
end

local function setReservation(box, vehicleId, workOrderId)
    if not M.isBox(box) or not box.isServer then
        return false, "serverOnly"
    end
    local spec = box[SPEC]
    local reservation = normalizeReservation(vehicleId, workOrderId)
    if reservation.vehicleId == spec.reservation.vehicleId
        and reservation.workOrderId == spec.reservation.workOrderId then
        return true
    end
    spec.reservation = reservation
    if box.raiseDirtyFlags ~= nil then
        box:raiseDirtyFlags(spec.dirtyFlag)
    end
    return true
end

--- Server only: a running work order takes the box. A box already held by
--- another order, or a preview sample, cannot be reserved.
function M.reserve(box, vehicleUniqueId, workOrderId)
    local state = M.getState(box)
    if state == nil or state.isPreview or M.isHeld(box) then
        return false, "invalidPartsBox"
    elseif type(vehicleUniqueId) ~= "string" or vehicleUniqueId == ""
        or (tonumber(workOrderId) or 0) <= 0 then
        return false, "invalidReservation"
    end
    local heldVehicle, heldOrder = M.getReservation(box)
    if heldVehicle ~= nil and (heldVehicle ~= vehicleUniqueId or heldOrder ~= math.floor(workOrderId)) then
        return false, "partsBoxReserved"
    end
    return setReservation(box, vehicleUniqueId, workOrderId)
end

--- Server only: frees the box again.
function M.release(box)
    return setReservation(box, nil, nil)
end

-- ==========================================================
--                     SPAWNING AND PREVIEW
-- ==========================================================

local function onBoxLoaded(_, vehicles, loadingState, arguments)
    if loadingState ~= VehicleLoadingState.OK or vehicles == nil or vehicles[1] == nil then
        Logging.error("ADS: Could not load spare parts box (%s)", tostring(loadingState))
        for _, vehicle in ipairs(vehicles or {}) do
            if not vehicle.isDeleted then
                vehicle:delete()
            end
        end
        if arguments.callback ~= nil then
            arguments.callback(nil)
        end
        return
    end
    print(string.format("ADS: Parts box %s created for %s", arguments.sizeName, arguments.vehicleName))
    if arguments.callback ~= nil then
        arguments.callback(vehicles[1])
    end
end

-- Name of the vehicle a box is for; a shop target (ADS_PartsShop) has no
-- vehicle instance, only its store item.
local function getTargetName(vehicle)
    if vehicle.isShopTarget then
        return ADS_PartsShop.getShopTargetName(vehicle)
    end
    return vehicle.getFullName ~= nil and vehicle:getFullName() or vehicle:getName()
end

-- Identity of a new box for a part of the target vehicle; nil and an error
-- text for an unknown component, size or tier.
local function createBoxState(vehicle, componentId, sizeName, tier, isPreview)
    local profile = getConfig().PREVIEW_SIZES[sizeName]
    if profile == nil or PREVIEW_XML_FILES[sizeName] == nil or getPartIdNameKey(componentId) == nil then
        return nil, "Unknown component or size."
    end
    tier = string.upper(tier or "OEM")
    if LABEL_TEXTURES[tier] == nil or ADS_Config.COMPONENTS.PART_TIERS[tier] == nil then
        return nil, "Unknown tier. Use OEM, AFTERMARKET, PREMIUM or USED."
    end
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local brand = storeItem ~= nil and g_brandManager:getBrandByIndex(storeItem.brandIndex) or nil
    return normalizeState({
        componentId = componentId,
        vehicleName = getTargetName(vehicle),
        brandName = brand ~= nil and brand.name or "LIZARD",
        isPreview = isPreview,
        tier = tier,
        width = profile.width, height = profile.height, length = profile.length, mass = profile.mass,
        vehicleModel = isPreview and "" or M.getVehicleModelKey(vehicle)
    })
end

local function loadBox(state, sizeName, farmId, position, cost, callback, atStore)
    initializePartCondition(state)
    local data = VehicleLoadingData.new()
    local filename = not state.isPreview and PART_XML_FILES[state.componentId] or PREVIEW_XML_FILES[sizeName]
    data:setFilename(MOD_DIRECTORY .. filename)
    data:setCustomParameter(LOAD_PARAMETER, state)
    if cost ~= nil and ADS_ServiceMaterial ~= nil then
        data:setCustomParameter(ADS_ServiceMaterial.LOAD_PARAMETER, math.max(tonumber(cost) or 0, 0))
    end
    if not (atStore and ADS_Utils.setStoreDeliveryPlace(data)) then
        if atStore then
            Logging.warning("ADS: No free shop delivery place, parts box placed beside the vehicle")
        end
        data:setPosition(position[1], position[2], position[3])
        if position[4] ~= nil and data.setRotation ~= nil then
            data:setRotation(0, position[4], 0)
        end
    end
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(farmId)
    data:load(onBoxLoaded, M, {sizeName = sizeName, vehicleName = state.vehicleName, callback = callback})
end

--- Server only: creates the box of one part of a component for the
--- vehicle's model; vehicle may be a shop target of ADS_PartsShop (a model
--- without an instance, which then needs options.position). options: cost (purchase cost carried by the box, default
--- 0), farmId (default: the vehicle owner), atStore (deliver to a free shop
--- delivery place like a bought item; falls back to the position below),
--- position {x, y, z[, rotY]} (default: beside the vehicle), offset (along the
--- vehicle for the default position), callback(box or nil) once loaded. The caller charges the farm; the box
--- only carries the cost so installing it never bills the part again.
--- partState keeps a removed part's condition, faults and diagnostic result.
--- isUsed marks a removed part independently of its tier and condition.
function M.spawnBox(vehicle, componentId, tier, options)
    if g_server == nil or vehicle == nil or vehicle.isDeleted then
        return false, "A parts box requires a server and a vehicle."
    end
    options = options or {}
    local sizeName = M.getComponentSizeName(componentId)
    local state, errorText = createBoxState(vehicle, componentId, sizeName, tier, false)
    if state == nil then
        return false, errorText
    end
    if state.vehicleModel == "" then
        return false, "The vehicle has no model file."
    end
    state.isUsed = options.isUsed == true
    -- Removed parts keep their actual condition instead of rolling a new
    -- USED part. Faults stay on the server until the part returns to service.
    if options.partState ~= nil then
        if type(options.partState) ~= "table" then
            return false, "Invalid removed part condition."
        end
        for _, field in ipairs({"resource", "stress"}) do
            local value = options.partState[field]
            if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then
                return false, "Invalid removed part condition."
            end
            state[field] = value
        end
        if state.isUsed then
            state.defect = options.partState.defect == true
            state.defectRevealed = state.defect and options.partState.defectRevealed == true
            state.breakdowns = type(options.partState.breakdowns) == "string" and options.partState.breakdowns or ""
        end
    end
    local position = options.position
    if position == nil and vehicle.isShopTarget then
        return false, "A box for a shop model needs a fallback position."
    elseif position == nil then
        position = {ADS_Utils.getDropPositionBesideVehicle(vehicle, options.offset)}
    end
    loadBox(state, sizeName, options.farmId or vehicle:getOwnerFarmId(), position,
        options.cost or 0, options.callback, options.atStore == true)
    return true
end

--- Free display sample of any size for visual checks; it fits no vehicle.
function M.spawnPreview(vehicle, componentId, sizeName, offset, tier)
    if g_server == nil or vehicle == nil or vehicle.isDeleted then
        return false, "Preview creation requires a server and a vehicle."
    end
    local state, errorText = createBoxState(vehicle, componentId, sizeName, tier, true)
    if state == nil then
        return false, errorText
    end
    loadBox(state, sizeName, vehicle:getOwnerFarmId(), {ADS_Utils.getDropPositionBesideVehicle(vehicle, offset)}, nil, nil)
    return true
end

function M.clearPreviews(farmId)
    if g_server == nil or g_currentMission == nil or farmId == nil then
        return 0
    end
    local samples = {}
    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local spec = vehicle[SPEC]
        if spec ~= nil and spec.state.isPreview and not spec.isStorageDisplay and vehicle:getOwnerFarmId() == farmId then
            table.insert(samples, vehicle)
        end
    end
    -- Deletion changes the vehicle list, so collect all samples first.
    for _, vehicle in ipairs(samples) do
        vehicle:delete()
    end
    return #samples
end
