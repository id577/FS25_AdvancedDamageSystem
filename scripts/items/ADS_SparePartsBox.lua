-- ==========================================================
--                      SPARE PARTS BOX
-- ==========================================================
-- One visible filter-box mesh serves all sizes. S/M/L bodies have baked mesh
-- collisions: FS25 forbids scaling a dynamic root, and scaling a cooked compound
-- child does not safely resize its physics. Only the visible mesh is scaled.
-- Labels live in unscaled space to preserve lettering and brand proportions.
-- A landscape label shares one layout across parts/brands. Tier selects its
-- badge artwork; Used leaves that area empty. All lettering remains English.
-- Optional colored logos: images/textures/sparePartsBox/brands/<BRAND>.dds
-- (or .png). Game UI logos use a dark backing so white artwork stays visible.
-- Identity and dimensions are immutable after creation, written through one
-- field list to loading data, the savegame and the initial network stream.
-- No ordering, installation or repair rules belong to this physical item.
-- ads_previewPartsBoxes creates free, non-saleable samples for visual checks.

ADS_SparePartsBox = ADS_SparePartsBox or {}
local M = ADS_SparePartsBox
local MOD_DIRECTORY = g_currentModDirectory
local SPEC = "spec_" .. g_currentModName .. ".adsSparePartsBox"
local SAVE_KEY = g_currentModName .. ".adsSparePartsBox"
local LOAD_PARAMETER = "adsSparePartsBox"
local PREVIEW_XML_FILES = {
    S = "objects/sparePartsBox/sparePartsBoxS.xml",
    M = "objects/sparePartsBox/sparePartsBox.xml",
    L = "objects/sparePartsBox/sparePartsBoxL.xml"
}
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
local STATE_FIELDS = {
    {name = "componentId", type = "STRING", default = ""},
    {name = "vehicleName", type = "STRING", default = ""},
    {name = "brandName", type = "STRING", default = "LIZARD"},
    {name = "isPreview", type = "BOOL", default = true},
    {name = "width", type = "FLOAT", default = 0.45},
    {name = "height", type = "FLOAT", default = 0.35},
    {name = "length", type = "FLOAT", default = 0.30},
    {name = "mass", type = "FLOAT", default = 8},
    {name = "tier", type = "STRING", default = "OEM"}
}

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

local function readState(readValue)
    local values = {}
    for _, field in ipairs(STATE_FIELDS) do
        values[field.name] = readValue(field)
    end
    return normalizeState(values)
end

local function writeState(state, writeValue)
    for _, field in ipairs(STATE_FIELDS) do
        writeValue(field, state[field.name])
    end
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

local function getPartName(state)
    local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition(state.componentId) or nil
    return getEnglishText(definition ~= nil and definition.name or "ads_spare_parts_box_name")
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
    for _, field in ipairs({"visualNode", "collisionNode", "panelTemplate", "logoTemplate"}) do
        schema:register(XMLValueType.NODE_INDEX, key .. "#" .. field, "Box " .. field)
    end
    schema:register(XMLValueType.VECTOR_3, key .. "#sourceSize", "Source mesh width, height and length [m]")
    schema:register(XMLValueType.VECTOR_3, key .. "#physicalSize", "Baked collider width, height and length [m]")
    schema:setXMLSpecializationType()
    for _, field in ipairs(STATE_FIELDS) do
        Vehicle.xmlSchemaSavegame:register(XMLValueType[field.type],
            "vehicles.vehicle(?)." .. SAVE_KEY .. "#" .. field.name, "Box " .. field.name)
    end
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onUpdate", "saveToXMLFile", "onWriteStream", "onReadStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    for _, name in ipairs({"getName", "showInfo", "getMeshNodes"}) do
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
    component.defaultMass = state.mass / 1000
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
--                       DYNAMIC LABELS
-- ==========================================================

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

local function createPlane(parent, font, material, width, height)
    local node = font:getClonedShape(parent, false)
    -- The font's template is offset in its resource scene.
    setTranslation(node, 0, 0, 0)
    setRotation(node, 0, 0, 0)
    setMaterial(node, material, 0)
    setScale(node, width, height, 1)
    setVisibility(node, true)
    setShapeCastShadowmap(node, false)
    setClipDistance(node, 25)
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

local function createText(parent, font, text, x, y, width, height, color, centered)
    text = shortenText(text or "", 48)
    local count = utf8Strlen(text)
    if count == 0 then
        return
    end
    local holder = createGroup(parent, "labelText", x, y, 0.0006)
    local line = CharacterLine.new(holder, font, count)
    line:setUseNormalMap(false)
    line:setColor(color or {0.015, 0.018, 0.018, 1})
    line:setTextAlignment(centered and RenderText.ALIGN_CENTER or RenderText.ALIGN_LEFT)
    line:setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    line:setCharacterSpacing(CHARACTER_SPACING)
    line:setSizeAndScale(math.min(height, width / getTextWidthRatio(font, text)), TEXT_SCALE_X, 1)
    line:setText(text)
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
    if not vehicle.isClient then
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
    spec.labelRoot = createGroup(vehicle.components[1].node, "partsLabels", 0, 0, 0)
    local width = state.width * 0.90
    local height = width / LABEL_ASPECT
    local panelMaterial = setMaterialDiffuseMapFromFile(getMaterial(spec.panelTemplate, 0),
        MOD_DIRECTORY .. "images/textures/sparePartsBox/" .. LABEL_TEXTURES[state.tier], true, true, false)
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
        createPlane(face, font, panelMaterial, width, height)
        if logoMaterial ~= nil then
            if backingMaterial ~= nil then
                local backing = createGroup(face, "brandBacking", width * 0.35, height * 0.18, 0.0004)
                createPlane(backing, font, backingMaterial, width * 0.26, height * 0.50)
            end
            local logoHeight = math.min(height * 0.44, width * 0.115)
            local holder = createGroup(face, "brandLogo", width * 0.35, height * 0.18, 0.0005)
            createPlane(holder, font, logoMaterial, logoHeight * 2, logoHeight)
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
                width * 0.35, -height * 0.325, width * 0.225, height * 0.205, {1, 1, 1, 1}, true)
        end
    end
    return true
end

-- ==========================================================
--                     LIFECYCLE AND STATE
-- ==========================================================

function M:onLoad(savegame)
    local spec = self[SPEC]
    for _, field in ipairs({"visualNode", "collisionNode", "panelTemplate", "logoTemplate"}) do
        spec[field] = self.xmlFile:getValue("vehicle.adsSparePartsBox#" .. field, nil, self.components, self.i3dMappings)
    end
    -- XML VECTOR_3 values are returned as three numbers, not as a table.
    spec.sourceSize = {self.xmlFile:getValue("vehicle.adsSparePartsBox#sourceSize")}
    spec.physicalSize = {self.xmlFile:getValue("vehicle.adsSparePartsBox#physicalSize")}
    local initialState = self.vehicleLoadingData ~= nil
        and self.vehicleLoadingData:getCustomParameter(LOAD_PARAMETER) or nil
    spec.state = normalizeState(initialState)
    if savegame ~= nil then
        spec.state = readState(function(field)
            return savegame.xmlFile:getValue(savegame.key .. "." .. SAVE_KEY .. "#" .. field.name, field.default)
        end)
    end
    applyGeometry(self)
    spec.labelsPending = self.isClient
end

function M:onLoadFinished(savegame)
    self[SPEC].labelsPending = not buildLabels(self)
end

function M:onUpdate(dt)
    if self[SPEC].labelsPending then
        self[SPEC].labelsPending = not buildLabels(self)
    end
end

function M:saveToXMLFile(xmlFile, key, usedModNames)
    writeState(self[SPEC].state, function(field, value)
        xmlFile:setValue(key .. "." .. SAVE_KEY .. "#" .. field.name, value)
    end)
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
    end)
end

function M:onReadStream(streamId, connection)
    self[SPEC].state = readState(function(field)
        if field.type == "STRING" then
            return streamReadString(streamId)
        elseif field.type == "BOOL" then
            return streamReadBool(streamId)
        end
        return streamReadFloat32(streamId)
    end)
    applyGeometry(self)
    self[SPEC].labelsPending = not buildLabels(self)
end

function M:getName(superFunc)
    return getPartName(self[SPEC].state)
end

function M:showInfo(superFunc, box)
    superFunc(self, box)
    box:addLine(getEnglishText("ads_spare_parts_for_vehicle"), self[SPEC].state.vehicleName)
end

function M:getMeshNodes(superFunc)
    return {self[SPEC].collisionNode}
end

-- ==========================================================
--                        VISUAL PREVIEW
-- ==========================================================

local function onPreviewLoaded(_, vehicles, loadingState, arguments)
    if loadingState ~= VehicleLoadingState.OK then
        Logging.error("ADS: Could not load spare parts box preview (%s)", tostring(loadingState))
        for _, vehicle in ipairs(vehicles or {}) do
            if not vehicle.isDeleted then
                vehicle:delete()
            end
        end
        return
    end
    print(string.format("ADS: Parts box %s created for %s", arguments.sizeName, arguments.vehicleName))
end

function M.spawnPreview(vehicle, componentId, sizeName, offset, tier)
    if g_server == nil or vehicle == nil or vehicle.isDeleted then
        return false, "Preview creation requires a server and a vehicle."
    end
    local profile = getConfig().PREVIEW_SIZES[sizeName]
    local definition = ADS_Components.getComponentDefinition(componentId)
    if profile == nil or PREVIEW_XML_FILES[sizeName] == nil or definition == nil then
        return false, "Unknown component or size."
    end
    tier = string.upper(tier or "OEM")
    if LABEL_TEXTURES[tier] == nil or ADS_Config.COMPONENTS.PART_TIERS[tier] == nil then
        return false, "Unknown tier. Use OEM, AFTERMARKET, PREMIUM or USED."
    end
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local brand = storeItem ~= nil and g_brandManager:getBrandByIndex(storeItem.brandIndex) or nil
    local state = normalizeState({
        componentId = componentId,
        vehicleName = vehicle.getFullName ~= nil and vehicle:getFullName() or vehicle:getName(),
        brandName = brand ~= nil and brand.name or "LIZARD",
        tier = tier,
        width = profile.width, height = profile.height, length = profile.length, mass = profile.mass
    })
    local root = vehicle.components[1].node
    local halfWidth = vehicle.size ~= nil and (vehicle.size.width or 4) * 0.5 or 2
    local x, _, z = localToWorld(root, halfWidth + 1.5, 0, offset or 0)
    local y = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + 0.15
    local data = VehicleLoadingData.new()
    data:setFilename(MOD_DIRECTORY .. PREVIEW_XML_FILES[sizeName])
    data:setCustomParameter(LOAD_PARAMETER, state)
    data:setPosition(x, y, z)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(vehicle:getOwnerFarmId())
    data:load(onPreviewLoaded, M, {sizeName = sizeName, vehicleName = state.vehicleName})
    return true
end

function M.clearPreviews(farmId)
    if g_server == nil or g_currentMission == nil or farmId == nil then
        return 0
    end
    local samples = {}
    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local spec = vehicle[SPEC]
        if spec ~= nil and spec.state.isPreview and vehicle:getOwnerFarmId() == farmId then
            table.insert(samples, vehicle)
        end
    end
    -- Deletion changes the vehicle list, so collect all samples first.
    for _, vehicle in ipairs(samples) do
        vehicle:delete()
    end
    return #samples
end
