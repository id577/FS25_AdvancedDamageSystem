ADS_DebugPanel = ADS_DebugPanel or {}

local M = ADS_DebugPanel

-- Component rows show lifetime operational stress alongside current stress.
-- The total comes from synchronized component state, never from HUD deltas.
-- Selected components show saved factor attribution, sorted by contribution.
-- Engine oil shows the burn and ageing multipliers separately.
-- Gallery pressure and its RPM-dependent adequacy are independent of oil film quality.
-- The starter panel shows the host's selected motor recording and keeps
-- the catch reading separate from live combustion after ON. Opening it
-- never starts or extends the simulation.

M.COMPONENT_SHORT_NAMES = {
    engine = "ENGINE",
    cooling = "COOLING",
    electrical = "ELECTRICAL",
    transmission = "TRANSMISSION",
    hydraulics = "HYDRAULICS / PTO",
    chassis = "CHASSIS",
    engineCore = "ENGINE CORE",
    engineAirAndLubrication = "AIR & LUBRICATION",
    fuelInjection = "FUEL INJECTION",
    coolingCircuit = "COOLING CIRCUIT",
    powerGenerationAndStarting = "GENERATION & STARTING",
    engineElectronics = "ENGINE ELECTRONICS",
    tractionCoupling = "TRACTION COUPLING",
    gearbox = "GEARBOX",
    finalDrive = "FINAL DRIVE",
    ptoDrive = "PTO DRIVE",
    hydraulicPower = "HYDRAULIC POWER",
    rearHitch = "REAR HITCH",
    braking = "BRAKING",
    steering = "STEERING",
    frontAxle = "FRONT AXLE",
    cylinderPistonCranktrain = "Cyl/Crank",
    cylinderHeadValveTrain = "Head/Valve",
    turbocharger = "Turbo",
    engineOilPump = "Oil Pump",
    highPressureFuelPump = "HP Fuel Pump",
    injectorSet = "Injectors",
    radiator = "Radiator",
    coolantPump = "Coolant Pump",
    thermostat = "Thermostat",
    coolingFanDrive = "Fan Drive",
    alternator = "Alternator",
    starterMotor = "Starter",
    engineControlUnit = "ECU",
    engineWiringHarness = "Wiring",
    dryClutchPack = "Dry Clutch",
    powershiftClutchPack = "PS Clutch",
    torqueConverter = "Torque Conv.",
    cvtVariator = "CVT Variator",
    manualGearSet = "Manual Gears",
    powershiftGearSet = "PS Gears",
    automaticGearSet = "Auto Gears",
    transmissionHydraulicControl = "Trans Hydr.",
    differentialFinalDrive = "Diff/Final",
    finalReductionSet = "Final Drive",
    ptoClutch = "PTO Clutch",
    ptoDriveShaft = "PTO Shaft",
    mainHydraulicPump = "Hydr. Pump",
    hydraulicValveBlock = "Valve Block",
    hydraulicHoses = "Hoses",
    hitchLiftCylinders = "Lift Cyl.",
    threePointHitch = "3-Point Hitch",
    brakeMechanisms = "Brakes",
    steeringMechanism = "Steering",
    frontDriveAxle = "Front Axle",
    plowShares = "Plow Shares",
    subsoilerShanks = "Subsoiler Shanks",
    cultivatorTines = "Cultivator Tines",
    harrowDiscs = "Harrow Discs",
    rollerDrums = "Roller Drums",
    implementToolBearings = "Tool Bearings",
    implementHydraulicCylinders = "Hyd Cylinders",
    implementHydraulicHoses = "Hyd Hoses",
    implementFrame = "Frame",
    implementRunningGear = "Running Gear"
}

function M.initialize(hud)
    hud.activeVehicleDebugPanel = {
        x = 0.165,
        y = 0.075,
        width = 0.60,
        padding = 0.01,
        lineHeight = 0.012,
        background = hud.panelBackgroundRounded,
        isVisible = false
    }

    hud.activeVehicleDebugCache = {
        refreshIntervalMs = 100,
        lastUpdateTime = -math.huge,
        vehicle = nil,
        background = nil,
        commands = nil,
        rectangles = nil
    }

    hud.debugMouse = {
        cursorActive = false,
        isDragging = false,
        pressedButton = nil,
        dragOffsetX = 0,
        dragOffsetY = 0,
        savedCameras = nil,
        hoverId = nil
    }
    hud.debugSelectedFactorId = nil
    hud.debugSelectedComponentId = nil
    hud.debugSelectedConsumableId = nil
    hud.debugSelectedTemperatureId = nil
    hud.debugSelectedImplementFactorKey = nil
    hud.debugSelectedImplementComponentKey = nil

    M.getSectionStates(hud)
end

function M.setVisible(hud, isVisible)
    hud.activeVehicleDebugPanel.isVisible = isVisible == true
end

local function isStarterPanelSelected(hud)
    return hud.vehicle ~= nil and hud.vehicle.isServer == true and AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.starterDebug == hud.vehicle
end

function M.setStarterVehicle(hud, vehicle)
    local previous = AdvancedDamageSystem.starterDebug
    if previous ~= vehicle then
        local spec = previous ~= nil and previous.spec_AdvancedDamageSystem or nil
        if spec ~= nil then
            spec.starterDebugLast = nil
        end
        AdvancedDamageSystem.starterDebug = vehicle
    end
    if hud ~= nil then
        hud.starterDebugCache = nil
        if vehicle ~= nil and M.getIsCursorActive(hud) then
            M.setCursorActive(hud, false)
        end
    end
end

function M.onVehicleChanged(hud, vehicle)
    if hud.vehicle == vehicle then
        return
    end

    if isStarterPanelSelected(hud) then
        M.setStarterVehicle(hud, nil)
    end
    if hud.debugMouse ~= nil and hud.debugMouse.cursorActive then
        M.setCursorActive(hud, false)
    end

    local cache = hud.activeVehicleDebugCache
    cache.lastUpdateTime = -math.huge
    cache.vehicle = nil
    cache.background = nil
    cache.commands = nil
    cache.rectangles = nil
    cache.buttons = nil
    hud.debugSelectedFactorId = nil
    hud.debugSelectedComponentId = nil
    hud.debugSelectedConsumableId = nil
    hud.debugSelectedTemperatureId = nil
    hud.debugSelectedImplementFactorKey = nil
    hud.debugSelectedImplementComponentKey = nil

    if hud.debugMouse ~= nil then
        hud.debugMouse.hoverId = nil
    end
end

function M.draw(hud)
    if g_currentMission == nil or not g_currentMission.isMasterUser or hud.vehicle == nil then
        return
    end
    if isStarterPanelSelected(hud) then
        M.drawStarterPanel(hud)
    elseif ADS_Config.DEBUG and hud.activeVehicleDebugPanel.isVisible then
        M.drawActiveVehicleHUD(hud)
    end
end

-- =====================================================================================
--                              MOUSE MODE
-- =====================================================================================

local function isInteractionAllowed(hud)
    return ADS_Config ~= nil
        and ADS_Config.DEBUG
        and g_currentMission ~= nil
        and g_currentMission.isMasterUser
        and hud.vehicle ~= nil
        and not isStarterPanelSelected(hud)
        and hud.activeVehicleDebugPanel ~= nil
        and hud.activeVehicleDebugPanel.isVisible == true
end

local function applyCameraRotation(vehicle, enableRotation, saved)
    saved = saved or {}

    if vehicle == nil or vehicle.spec_enterable == nil or vehicle.spec_enterable.cameras == nil then
        return enableRotation and nil or saved
    end

    for _, camera in ipairs(vehicle.spec_enterable.cameras) do
        if enableRotation then
            local entry = saved[camera]
            if entry ~= nil then
                camera.isRotatable = entry.wasRotatable
            end
        else
            saved[camera] = { wasRotatable = camera.isRotatable }
            camera.isRotatable = false
        end
    end

    return enableRotation and nil or saved
end

local function isInsideRect(posX, posY, rect)
    if rect == nil then
        return false
    end

    return posX >= rect.x
        and posX <= rect.x + rect.width
        and posY >= rect.y
        and posY <= rect.y + rect.height
end

local function translateCache(cache, dx, dy)
    if cache == nil then
        return
    end

    local background = cache.background
    if background ~= nil then
        background.x = background.x + dx
        background.y = background.y + dy
    end

    local commands = cache.commands
    if commands ~= nil then
        for _, command in ipairs(commands) do
            command.x = command.x + dx
            command.y = command.y + dy
        end
    end

    local rectangles = cache.rectangles
    if rectangles ~= nil then
        for _, rectangle in ipairs(rectangles) do
            rectangle.x = rectangle.x + dx
            rectangle.y = rectangle.y + dy
        end
    end

    local buttons = cache.buttons
    if buttons ~= nil then
        for _, buttonRect in ipairs(buttons) do
            buttonRect.x = buttonRect.x + dx
            buttonRect.y = buttonRect.y + dy
        end
    end
end

function M.getIsCursorActive(hud)
    return hud ~= nil and hud.debugMouse ~= nil and hud.debugMouse.cursorActive == true
end

function M.getSectionStates(hud)
    if hud.debugSectionStates == nil then
        hud.debugSectionStates = {
            overview = false,
            clogging = false,
            factors = false,
            components = false,
            consumables = false,
            temperature = false,
            drivetrain = false,
            hydraulics = false,
            electrical = false,
            implements = false,
            service = false,
            states = false,
            effects = false,
            aiCruise = false
        }
    end

    return hud.debugSectionStates
end

function M.setCursorActive(hud, active)
    local state = hud.debugMouse
    if state == nil or state.cursorActive == active then
        return
    end

    if active then
        if g_inputBinding ~= nil then
            g_inputBinding:setShowMouseCursor(true)
        end
        state.savedCameras = applyCameraRotation(hud.vehicle, false, state.savedCameras)
    else
        applyCameraRotation(hud.vehicle, true, state.savedCameras)
        state.savedCameras = nil
        if g_inputBinding ~= nil then
            g_inputBinding:setShowMouseCursor(false)
        end
    end

    state.isDragging = false
    state.cursorActive = active
end

function M.onMouseEvent(hud, posX, posY, isDown, isUp, button)
    local state = hud.debugMouse
    if state == nil then
        return
    end

    if g_gui ~= nil and g_gui:getIsGuiVisible() then
        state.hoverId = nil
        state.pressedButton = nil
        state.isDragging = false
        return
    end

    if not isInteractionAllowed(hud) then
        if state.cursorActive then
            M.setCursorActive(hud, false)
        end
        state.hoverId = nil
        state.pressedButton = nil
        state.isDragging = false
        return
    end

    if state.cursorActive
        and g_inputBinding ~= nil
        and g_inputBinding.getShowMouseCursor ~= nil
        and not g_inputBinding:getShowMouseCursor() then
        g_inputBinding:setShowMouseCursor(true)
    end

    state.hoverId = nil
    if state.cursorActive then
        for _, buttonRect in ipairs(hud.activeVehicleDebugCache.buttons or {}) do
            if isInsideRect(posX, posY, buttonRect) then
                state.hoverId = buttonRect.id
                break
            end
        end
    end

    if isDown then
        if state.pressedButton == nil then
            state.pressedButton = button

            if button == Input.MOUSE_BUTTON_RIGHT then
                M.setCursorActive(hud, not state.cursorActive)
            elseif button == Input.MOUSE_BUTTON_LEFT and state.cursorActive then
                local hitButton = nil
                for _, buttonRect in ipairs(hud.activeVehicleDebugCache.buttons or {}) do
                    if isInsideRect(posX, posY, buttonRect) then
                        hitButton = buttonRect
                        break
                    end
                end

                if hitButton ~= nil then
                    if hitButton.kind == "factor" then
                        hud.debugSelectedFactorId = hud.debugSelectedFactorId == hitButton.factorId
                            and nil
                            or hitButton.factorId
                    elseif hitButton.kind == "component" then
                        hud.debugSelectedComponentId = hud.debugSelectedComponentId == hitButton.componentId
                            and nil
                            or hitButton.componentId
                    elseif hitButton.kind == "consumable" then
                        hud.debugSelectedConsumableId = hud.debugSelectedConsumableId == hitButton.consumableId
                            and nil
                            or hitButton.consumableId
                    elseif hitButton.kind == "temperature" then
                        hud.debugSelectedTemperatureId = hud.debugSelectedTemperatureId == hitButton.temperatureId
                            and nil
                            or hitButton.temperatureId
                    elseif hitButton.kind == "implementFactor" then
                        hud.debugSelectedImplementFactorKey = hud.debugSelectedImplementFactorKey == hitButton.implementFactorKey
                            and nil
                            or hitButton.implementFactorKey
                    elseif hitButton.kind == "implementComponent" then
                        hud.debugSelectedImplementComponentKey = hud.debugSelectedImplementComponentKey == hitButton.implementComponentKey
                            and nil
                            or hitButton.implementComponentKey
                    else
                        local sectionStates = M.getSectionStates(hud)
                        local current = sectionStates[hitButton.id]
                        if current == nil then
                            current = hitButton.defaultExpanded == true
                        end
                        sectionStates[hitButton.id] = not current
                    end

                    local cache = hud.activeVehicleDebugCache
                    cache.lastUpdateTime = -math.huge
                    cache.commands = nil
                    cache.background = nil
                    cache.rectangles = nil
                    cache.buttons = nil
                else
                    local panel = hud.activeVehicleDebugPanel
                    local background = hud.activeVehicleDebugCache.background
                    if panel ~= nil and isInsideRect(posX, posY, background) then
                        state.isDragging = true
                        state.dragOffsetX = posX - panel.x
                        state.dragOffsetY = posY - panel.y
                    end
                end
            end
        end
    elseif isUp then
        if state.pressedButton == Input.MOUSE_BUTTON_LEFT then
            state.isDragging = false
        end
        state.pressedButton = nil
    end

    if state.isDragging then
        local panel = hud.activeVehicleDebugPanel
        local background = hud.activeVehicleDebugCache.background
        local height = background ~= nil and background.height or 0.3
        local newX = math.clamp(posX - state.dragOffsetX, 0.002, math.max(1 - panel.width - 0.002, 0.002))
        local newY = math.clamp(posY - state.dragOffsetY, 0.002, math.max(1 - height - 0.002, 0.002))
        local dx, dy = newX - panel.x, newY - panel.y

        if math.abs(dx) > 0.0000001 or math.abs(dy) > 0.0000001 then
            panel.x = newX
            panel.y = newY
            translateCache(hud.activeVehicleDebugCache, dx, dy)
        end
    end
end

local COMPONENT_GRID_COLUMNS = 3
local COMPONENT_PREFERRED_ORDER = {
    "engine",
    "transmission",
    "hydraulics",
    "cooling",
    "electrical",
    "chassis"
}

local function getComponentDebugName(definition)
    if definition == nil then
        return "?"
    end

    local shortName = M.COMPONENT_SHORT_NAMES[definition.id]
    if shortName ~= nil then
        return shortName
    end

    if g_i18n ~= nil and g_i18n.hasText ~= nil
        and definition.name ~= nil and g_i18n:hasText(definition.name) then
        return g_i18n:getText(definition.name)
    end
    return tostring(definition.id or definition.name or "?")
end

local function buildComponentDebugView(vehicle, spec, selectedComponentId)
    local view = {
        sections = {},
        sectionsById = {},
        entriesById = {},
        componentCount = 0,
        lowResourceCount = 0,
        stressedCount = 0,
        maxWearEntry = nil
    }

    for _, systemDefinition in ipairs((ADS_Components ~= nil and ADS_Components.REGISTRY) or {}) do
        local systemComponents = {}
        for _, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
            for _, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                local componentState = spec.components ~= nil and spec.components[componentDefinition.id] or nil
                if componentState ~= nil then
                    local componentDebug = spec.componentDebug ~= nil
                        and spec.componentDebug[componentDefinition.id]
                        or nil
                    local resourceLossPerHour = math.max(
                        tonumber(componentDebug ~= nil and componentDebug.resourceLossPerHour) or 0,
                        0
                    )
                    local baseResourceLossPerHour = math.max(
                        tonumber(componentDebug ~= nil and componentDebug.baseResourceLossPerHour)
                            or resourceLossPerHour,
                        0
                    )
                    local resourceLossRateRatio = math.max(
                        tonumber(componentDebug ~= nil and componentDebug.resourceLossRateRatio)
                            or (resourceLossPerHour > 0 and 1 or 0),
                        0
                    )
                    local entry = {
                        id = componentDefinition.id,
                        name = getComponentDebugName(componentDefinition),
                        definition = componentDefinition,
                        state = componentState,
                        debug = componentDebug or {},
                        systemId = systemDefinition.id,
                        systemName = getComponentDebugName(systemDefinition),
                        assemblyId = assemblyDefinition.id,
                        assemblyName = getComponentDebugName(assemblyDefinition),
                        resource = math.clamp(tonumber(componentState.resource) or 0, 0, 1),
                        efficiency = math.clamp(tonumber(
                            ADS_Components.getComponentEfficiency(vehicle, componentDefinition.id)
                        ) or 1, 0, 1),
                        stress = math.max(tonumber(componentState.stress) or 0, 0),
                        totalStress = math.max(tonumber(componentState.totalStress) or 0, 0),
                        breakdownProgress = math.clamp(tonumber(
                            ADS_Components.getComponentBreakdownProgress(
                                vehicle,
                                componentDefinition.id
                            )
                        ) or 0, 0, 1),
                        resourceLossPerHour = resourceLossPerHour,
                        baseResourceLossPerHour = baseResourceLossPerHour,
                        resourceLossRateRatio = resourceLossRateRatio
                    }
                    entry.condition = 1.0 - entry.breakdownProgress
                    table.insert(systemComponents, entry)
                    view.entriesById[entry.id] = entry
                    view.componentCount = view.componentCount + 1

                    if entry.resource < 0.75 then
                        view.lowResourceCount = view.lowResourceCount + 1
                    end
                    if entry.stress > 0.0001 then
                        view.stressedCount = view.stressedCount + 1
                    end
                    if view.maxWearEntry == nil
                        or entry.resourceLossRateRatio > view.maxWearEntry.resourceLossRateRatio then
                        view.maxWearEntry = entry
                    end
                end
            end
        end

        if #systemComponents > 0 then
            local section = {
                id = systemDefinition.id,
                title = getComponentDebugName(systemDefinition),
                resource = math.clamp(
                    tonumber(ADS_Components.getComponentSystemResource(vehicle, systemDefinition.id)) or 0,
                    0,
                    1
                ),
                components = systemComponents,
                lineCount = 3 + #systemComponents
            }
            table.insert(view.sections, section)
            view.sectionsById[section.id] = section
        end
    end

    view.title = "COMPONENTS"
    if selectedComponentId ~= nil and view.entriesById[selectedComponentId] ~= nil then
        view.stressHistory = ADS_Components.getComponentStressHistory(vehicle, selectedComponentId)
    end
    return view
end

local function buildComponentGridLayout(view, lineHeight)
    local layout = {
        columns = COMPONENT_GRID_COLUMNS,
        gapX = 0.008,
        rowGap = lineHeight * 0.5,
        detailGap = lineHeight * 0.5,
        rows = {},
        gridHeight = 0,
        totalHeight = 0
    }
    local orderedSections = {}
    local orderedSectionIds = {}
    for _, systemId in ipairs(COMPONENT_PREFERRED_ORDER) do
        local section = view.sectionsById[systemId]
        if section ~= nil then
            table.insert(orderedSections, section)
            orderedSectionIds[systemId] = true
        end
    end
    for _, section in ipairs(view.sections) do
        if not orderedSectionIds[section.id] then
            table.insert(orderedSections, section)
        end
    end

    for index, section in ipairs(orderedSections) do
        local rowIndex = math.floor((index - 1) / layout.columns) + 1
        local columnIndex = ((index - 1) % layout.columns) + 1
        local row = layout.rows[rowIndex]
        if row == nil then
            row = { sections = {}, lineCount = 0 }
            layout.rows[rowIndex] = row
        end
        row.sections[columnIndex] = section
        row.lineCount = math.max(row.lineCount, section.lineCount)
    end

    for rowIndex, row in ipairs(layout.rows) do
        layout.gridHeight = layout.gridHeight + row.lineCount * lineHeight
        if rowIndex < #layout.rows then
            layout.gridHeight = layout.gridHeight + layout.rowGap
        end
    end
    if #view.sections > 0 then
        layout.totalHeight = layout.gridHeight + layout.detailGap + lineHeight * 5
        if view.stressHistory ~= nil then
            -- Gap, title, column headers and all recorded factors (or an empty row).
            layout.totalHeight = layout.totalHeight + lineHeight * (3 + math.max(#view.stressHistory, 1))
        end
    end
    return layout
end

local function getRemainingValueColor(value)
    if value >= 0.75 then
        return {0.82, 0.92, 1.0, 1}
    elseif value >= 0.50 then
        return {1.0, 0.86, 0.30, 1}
    elseif value >= 0.25 then
        return {1.0, 0.56, 0.18, 1}
    end
    return {1.0, 0.24, 0.20, 1}
end

local function getEfficiencyColor(value)
    if value >= 0.95 then
        return {0.82, 0.92, 1.0, 1}
    elseif value >= 0.80 then
        return {1.0, 0.86, 0.30, 1}
    elseif value >= 0.60 then
        return {1.0, 0.56, 0.18, 1}
    end
    return {1.0, 0.24, 0.20, 1}
end

local function getStressColor(value, ceiling)
    value = math.max(tonumber(value) or 0, 0)
    ceiling = math.max(tonumber(ceiling) or 0, 0.0001)
    local ratio = math.clamp(value / ceiling, 0, 1)

    if value <= 0.0001 then
        return {0.48, 0.52, 0.58, 0.88}
    elseif ratio < 0.25 then
        return {1.0, 0.86, 0.30, 1}
    elseif ratio < 0.50 then
        return {1.0, 0.64, 0.20, 1}
    elseif ratio < 0.75 then
        return {1.0, 0.45, 0.18, 1}
    end
    return {1.0, 0.24, 0.20, 1}
end

local function getWearColor(rateRatio, resourceLossPerHour)
    if resourceLossPerHour <= 0.0000001 then
        return {0.48, 0.52, 0.58, 0.88}
    elseif rateRatio <= 1.10 then
        return {0.82, 0.92, 1.0, 1}
    elseif rateRatio <= 1.50 then
        return {1.0, 0.86, 0.30, 1}
    elseif rateRatio <= 2.50 then
        return {1.0, 0.56, 0.18, 1}
    end
    return {1.0, 0.24, 0.20, 1}
end

local COMPONENT_WEAR_STATUS = {
    none = {label = "NO WEAR", shortLabel = "NONE", color = {0.48, 0.52, 0.58, 0.88}},
    passive = {label = "PASSIVE", shortLabel = "PASS", color = {0.46, 0.86, 0.58, 1}},
    idle = {label = "IDLE", shortLabel = "IDLE", color = {1.0, 0.86, 0.30, 1}},
    active = {label = "ACTIVE", shortLabel = "ACT", color = {1.0, 0.64, 0.20, 1}},
    elevated = {label = "ELEVATED", shortLabel = "HIGH", color = {1.0, 0.24, 0.20, 1}}
}

local function getComponentWearStatus(componentEntry)
    local debugData = componentEntry.debug or {}
    if componentEntry.resourceLossPerHour <= 0.0000001 then
        return COMPONENT_WEAR_STATUS.none
    elseif math.max(tonumber(debugData.factorWearRate) or 0, 0) > 0.0000001 then
        return COMPONENT_WEAR_STATUS.elevated
    elseif debugData.isActive == true then
        return COMPONENT_WEAR_STATUS.active
    elseif debugData.isIdle == true then
        return COMPONENT_WEAR_STATUS.idle
    elseif debugData.isPassive == true then
        return COMPONENT_WEAR_STATUS.passive
    end
    return COMPONENT_WEAR_STATUS.none
end

local function getComponentFactorParts(vehicle, componentEntry)
    local parts = {}
    local visitedFactorIds = {}
    local wearFactors = componentEntry.definition.wearFactors or {}

    local function addFactor(factorId, factorDefinition)
        local multiplier = wearFactors[factorId]
        if multiplier == nil then
            return
        end

        local intensity = ADS_Factors ~= nil and ADS_Factors.get ~= nil
            and math.max(tonumber(ADS_Factors.get(vehicle, factorId, componentEntry.definition.assemblyId)) or 0, 0)
            or 0
        table.insert(parts, string.format(
            "%s x%.2f [I=%.2f]",
            factorDefinition ~= nil and factorDefinition.debugName or factorId,
            math.max(tonumber(multiplier) or 0, 0),
            intensity
        ))
        visitedFactorIds[factorId] = true
    end

    for _, factorDefinition in ipairs((ADS_Factors ~= nil and ADS_Factors.DEFINITIONS) or {}) do
        addFactor(factorDefinition.id, factorDefinition)
    end

    local remainingFactorIds = {}
    for factorId, _ in pairs(wearFactors) do
        if not visitedFactorIds[factorId] then
            table.insert(remainingFactorIds, factorId)
        end
    end
    table.sort(remainingFactorIds)
    for _, factorId in ipairs(remainingFactorIds) do
        local factorDefinition = ADS_Factors ~= nil and ADS_Factors.DEFINITIONS_BY_ID ~= nil
            and ADS_Factors.DEFINITIONS_BY_ID[factorId]
            or nil
        addFactor(factorId, factorDefinition)
    end
    for eventId, impact in pairs(componentEntry.definition.eventWearFactors or {}) do
        local definition = ADS_Factors.DEFINITIONS_BY_ID[eventId]
        local displayIntensity = ADS_Factors.getDisplayIntensity ~= nil
            and ADS_Factors.getDisplayIntensity(vehicle, eventId)
            or ADS_Factors.get(vehicle, eventId)
        local eventFormat = (g_i18n ~= nil and g_i18n.hasText ~= nil and g_i18n:hasText("ads_debug_event_impact_format"))
            and g_i18n:getText("ads_debug_event_impact_format")
            or "%s: -%.2f%% res / +%.2f%% str [I=%.2f]"
        table.insert(parts, string.format(eventFormat,
            definition ~= nil and definition.debugName or eventId,
            math.max(tonumber(impact.resourceLoss) or 0, 0) * 100,
            math.max(tonumber(impact.stress) or 0, 0) * 100,
            displayIntensity))
    end
    return parts
end

local function getComponentFactorLines(vehicle, componentEntry, textSize, maxWidth)
    local parts = getComponentFactorParts(vehicle, componentEntry)
    if #parts == 0 then
        return { "Factors: none" }
    end

    local lines = { "Factors x multiplier [current intensity]:" }
    for _, part in ipairs(parts) do
        local separator = lines[#lines] == "Factors x multiplier [current intensity]:" and " " or " | "
        local candidate = lines[#lines] .. separator .. part
        if #lines == 1 and getTextWidth(textSize, candidate) > maxWidth then
            table.insert(lines, part)
        elseif #lines == 2 then
            lines[2] = lines[2] .. " | " .. part
        else
            lines[1] = candidate
        end
    end
    return lines
end

local function drawComponentGrid(context, view, layout)
    local cardWidth = (
        context.gridWidth - (layout.columns - 1) * layout.gapX
    ) / layout.columns
    local cardPadding = 0.003
    local componentHeaderSize = context.textSize * 0.84
    local systemBarWidth = 0.030
    local systemBarHeight = context.lineHeight * 0.22
    local stressBarWidth = cardWidth * 0.07
    local stressBarHeight = context.lineHeight * 0.12
    local stressMarkerWidth = 0.0009
    local stressTextGap = 0.002
    local metricOffsets = {
        resource = cardWidth * 0.34,
        efficiency = cardWidth * 0.49,
        stress = cardWidth * 0.56,
        totalStress = cardWidth * 0.81,
        status = cardWidth * 0.94
    }
    local headerColor = {0.50, 0.56, 0.64, 0.95}
    local rowTopY = context.topY

    for rowIndex, row in ipairs(layout.rows) do
        for columnIndex = 1, layout.columns do
            local section = row.sections[columnIndex]
            if section ~= nil then
                local cardX = context.gridX
                    + (columnIndex - 1) * (cardWidth + layout.gapX)
                local cardHeight = section.lineCount * context.lineHeight
                context.queueRectangle(
                    cardX,
                    rowTopY - cardHeight + context.lineHeight * 0.12,
                    cardWidth,
                    cardHeight + context.lineHeight * 0.08,
                    {0.06, 0.08, 0.11, 0.20}
                )

                local systemColor = getRemainingValueColor(section.resource)
                local systemBarX = cardX + cardWidth - cardPadding - systemBarWidth
                local systemBarY = rowTopY - context.lineHeight * 0.84
                local systemValueText = string.format("%.1f%%", section.resource * 100)
                local titleSize = context.headerSize or context.textSize
                local titleY = rowTopY - context.lineHeight * 0.55
                local systemValueY = systemBarY + (systemBarHeight + context.textSize) * 0.5
                local systemValueWidth = getTextWidth(context.textSize, systemValueText)
                context.queueText(
                    cardX + cardPadding,
                    titleY,
                    titleSize,
                    string.upper(section.title),
                    {1, 1, 1, 1},
                    true
                )
                context.queueText(
                    systemBarX - systemValueWidth - 0.012,
                    systemValueY,
                    context.textSize,
                    systemValueText,
                    systemColor,
                    true
                )
                context.queueRectangle(
                    systemBarX,
                    systemBarY,
                    systemBarWidth,
                    systemBarHeight,
                    {0.13, 0.14, 0.17, 0.95}
                )
                context.queueRectangle(
                    systemBarX,
                    systemBarY,
                    systemBarWidth * section.resource,
                    systemBarHeight,
                    systemColor
                )
                context.queueRectangle(
                    cardX + cardPadding,
                    rowTopY - context.lineHeight * 1.50,
                    cardWidth - cardPadding * 2,
                    context.lineHeight * 0.10,
                    {0.34, 0.37, 0.42, 0.90}
                )

                local lineY = rowTopY - context.lineHeight * 1.78
                context.queueText(cardX + metricOffsets.resource, lineY, componentHeaderSize, "R%", headerColor, true)
                context.queueText(cardX + metricOffsets.efficiency, lineY, componentHeaderSize, "E%", headerColor, true)
                context.queueText(cardX + metricOffsets.stress, lineY, componentHeaderSize, "S%", headerColor, true)
                context.queueText(cardX + metricOffsets.totalStress, lineY, componentHeaderSize,
                    g_i18n:getText("ads_debug_total_stress_short"), headerColor, true)
                context.queueText(cardX + metricOffsets.status, lineY, componentHeaderSize, "MODE", headerColor, true)
                lineY = lineY - context.lineHeight

                for _, componentEntry in ipairs(section.components) do
                    local isSelected = componentEntry.id == context.self.debugSelectedComponentId
                    context.registerButton(
                        "component:" .. tostring(componentEntry.id),
                        cardX,
                        lineY - context.lineHeight * 0.82,
                        cardWidth,
                        context.lineHeight * 0.92,
                        "component",
                        componentEntry.id
                    )
                    if isSelected then
                        context.queueRectangle(
                            cardX,
                            lineY - context.lineHeight * 0.82,
                            cardWidth,
                            context.lineHeight * 0.92,
                            {0.24, 0.55, 0.90, 0.18}
                        )
                    end

                    context.queueText(
                        cardX + cardPadding,
                        lineY,
                        context.textSize,
                        componentEntry.name,
                        {0.82, 0.92, 1.0, 1},
                        false
                    )
                    local isEventBased = componentEntry.definition ~= nil
                        and componentEntry.definition.wearBehavior == "event"
                    local resourceText = isEventBased
                        and string.format("%.1f", componentEntry.resource * 100)
                        or string.format("%.1f (-%.2f)", componentEntry.resource * 100, componentEntry.resourceLossPerHour * 100)
                    context.queueText(
                        cardX + metricOffsets.resource,
                        lineY,
                        context.textSize,
                        resourceText,
                        getRemainingValueColor(componentEntry.resource),
                        false
                    )
                    context.queueText(
                        cardX + metricOffsets.efficiency,
                        lineY,
                        context.textSize,
                        string.format("%.1f", componentEntry.efficiency * 100),
                        getEfficiencyColor(componentEntry.efficiency),
                        false
                    )
                    local stressBarX = cardX + metricOffsets.stress
                    local stressCeiling = math.clamp(componentEntry.resource, 0, 1)
                    local stressValue = math.clamp(componentEntry.stress, 0, 1)
                    local stressColor = getStressColor(stressValue, stressCeiling)
                    local stressTextSize = context.textSize
                    local stressValueText = string.format("%.1f", componentEntry.stress * 100)
                    local stressDeltaText = string.format(
                        "(%+.1f)",
                        (tonumber(componentEntry.debug.stressDeltaPerHour) or 0) * 100
                    )
                    local stressValueX = stressBarX + stressBarWidth + stressTextGap
                    local stressTextWidth = getTextWidth(stressTextSize, stressValueText .. " " .. stressDeltaText)
                    local stressTextMaxWidth = cardX + metricOffsets.totalStress - stressTextGap - stressValueX
                    if stressTextWidth > stressTextMaxWidth then
                        stressTextSize = stressTextSize * stressTextMaxWidth / stressTextWidth
                    end
                    local stressDeltaX = stressValueX
                        + getTextWidth(stressTextSize, stressValueText .. " ")
                    local stressBarY = lineY - (stressTextSize + stressBarHeight) * 0.5
                    local stressMarkerOffset = math.clamp(
                        stressBarWidth * stressCeiling - stressMarkerWidth * 0.5,
                        0,
                        stressBarWidth - stressMarkerWidth
                    )
                    context.queueRectangle(
                        stressBarX,
                        stressBarY,
                        stressBarWidth,
                        stressBarHeight,
                        {0.13, 0.14, 0.17, 0.95}
                    )
                    context.queueRectangle(
                        stressBarX,
                        stressBarY,
                        stressBarWidth * stressValue,
                        stressBarHeight,
                        stressColor
                    )
                    -- Stress is shown on its absolute scale; the marker remains at
                    -- resource because that is the breakdown ceiling for this component.
                    context.queueRectangle(
                        stressBarX + stressMarkerOffset,
                        stressBarY - stressBarHeight * 0.70,
                        stressMarkerWidth,
                        stressBarHeight * 2.40,
                        {0.86, 0.92, 1.0, 0.95}
                    )
                    context.queueText(
                        stressValueX,
                        lineY,
                        stressTextSize,
                        stressValueText,
                        stressColor,
                        false
                    )
                    context.queueText(
                        stressDeltaX,
                        lineY,
                        stressTextSize,
                        stressDeltaText,
                        stressColor,
                        false
                    )
                    local wearStatus = getComponentWearStatus(componentEntry)
                    local totalStressText = string.format("%.2f", componentEntry.totalStress * 100)
                    local totalStressSize = context.textSize
                    local totalStressWidth = getTextWidth(totalStressSize, totalStressText)
                    local totalStressMaxWidth = metricOffsets.status - metricOffsets.totalStress - stressTextGap
                    if totalStressWidth > totalStressMaxWidth then
                        totalStressSize = totalStressSize * totalStressMaxWidth / totalStressWidth
                    end
                    context.queueText(
                        cardX + metricOffsets.totalStress,
                        lineY,
                        totalStressSize,
                        totalStressText,
                        {0.82, 0.92, 1.0, 1},
                        false
                    )
                    context.queueText(
                        cardX + metricOffsets.status,
                        lineY - context.lineHeight * 0.08,
                        context.textSize * 0.68,
                        wearStatus.shortLabel,
                        wearStatus.color,
                        true
                    )
                    lineY = lineY - context.lineHeight
                end
            end
        end

        rowTopY = rowTopY - row.lineCount * context.lineHeight
        if rowIndex < #layout.rows then
            rowTopY = rowTopY - layout.rowGap
        end
    end

    local selectedEntry = view.entriesById[context.self.debugSelectedComponentId]
    local detailText = "Click a component to show its diagnostics"
    local detailColor = {0.46, 0.49, 0.54, 0.82}
    local factorLines = {}
    if selectedEntry ~= nil then
        local debugData = selectedEntry.debug or {}
        local isEventBased = selectedEntry.definition ~= nil
            and selectedEntry.definition.wearBehavior == "event"
        if isEventBased then
            detailText = string.format(
                "%s > %s [%s] | %s | R %.1f%% E %.1f%% S %.1f%% (%+.2f%%/h) %s %.2f%% C %.1f%% (P %.3f%%/h) | event wear | factor load %.2f | reliability /%.2f",
                selectedEntry.systemName,
                selectedEntry.name,
                selectedEntry.id,
                getComponentWearStatus(selectedEntry).label,
                selectedEntry.resource * 100,
                selectedEntry.efficiency * 100,
                selectedEntry.stress * 100,
                (tonumber(debugData.stressDeltaPerHour) or 0) * 100,
                g_i18n:getText("ads_debug_total_stress_label"),
                selectedEntry.totalStress * 100,
                selectedEntry.condition * 100,
                math.max(tonumber(debugData.breakdownProgressRatePerHour) or 0, 0) * 100,
                math.max(tonumber(debugData.factorWearRate) or 0, 0),
                math.max(tonumber(debugData.reliabilityDivider) or 1, 0.0001)
            )
        else
            detailText = string.format(
                "%s > %s [%s] | %s | R %.1f%% (-%.2f%%/h) E %.1f%% S %.1f%% (%+.2f%%/h) %s %.2f%% C %.1f%% (P %.3f%%/h) | wear %.2fx normal; base -%.2f%%/h | factor load %.2f | reliability /%.2f",
                selectedEntry.systemName,
                selectedEntry.name,
                selectedEntry.id,
                getComponentWearStatus(selectedEntry).label,
                selectedEntry.resource * 100,
                selectedEntry.resourceLossPerHour * 100,
                selectedEntry.efficiency * 100,
                selectedEntry.stress * 100,
                (tonumber(debugData.stressDeltaPerHour) or 0) * 100,
                g_i18n:getText("ads_debug_total_stress_label"),
                selectedEntry.totalStress * 100,
                selectedEntry.condition * 100,
                math.max(tonumber(debugData.breakdownProgressRatePerHour) or 0, 0) * 100,
                selectedEntry.resourceLossRateRatio,
                selectedEntry.baseResourceLossPerHour * 100,
                math.max(tonumber(debugData.factorWearRate) or 0, 0),
                math.max(tonumber(debugData.reliabilityDivider) or 1, 0.0001)
            )
        end
        detailColor = getRemainingValueColor(selectedEntry.resource)
        factorLines = getComponentFactorLines(
            context.vehicle,
            selectedEntry,
            context.textSize,
            context.gridWidth
        )
    end

    local detailY = context.topY - layout.gridHeight - layout.detailGap
    local detailSize = context.textSize
    local detailWidth = getTextWidth(detailSize, detailText)
    if detailWidth > context.gridWidth and detailWidth > 0 then
        detailSize = detailSize * context.gridWidth / detailWidth
    end
    context.queueText(
        context.gridX + cardPadding,
        detailY,
        detailSize,
        detailText,
        detailColor,
        false
    )

    local factorLineColor = {0.72, 0.82, 0.94, 0.96}
    for index, factorLine in ipairs(factorLines) do
        local factorLineSize = context.textSize
        local factorLineWidth = getTextWidth(factorLineSize, factorLine)
        if factorLineWidth > context.gridWidth and factorLineWidth > 0 then
            factorLineSize = factorLineSize * context.gridWidth / factorLineWidth
        end
        context.queueText(
            context.gridX + cardPadding,
            detailY - index * context.lineHeight,
            factorLineSize,
            factorLine,
            factorLineColor,
            false
        )
    end

    local legendY = detailY - (#factorLines + 1) * context.lineHeight
    context.queueText(
        context.gridX + cardPadding,
        legendY,
        context.textSize * 0.78,
        "WEAR STATUS:",
        {0.82, 0.90, 1.0, 1},
        true
    )
    local legendX = context.gridX + cardPadding + getTextWidth(context.textSize * 0.78, "WEAR STATUS: ")
    for index, status in ipairs({
        COMPONENT_WEAR_STATUS.none,
        COMPONENT_WEAR_STATUS.passive,
        COMPONENT_WEAR_STATUS.idle,
        COMPONENT_WEAR_STATUS.active,
        COMPONENT_WEAR_STATUS.elevated
    }) do
        context.queueText(
            legendX,
            legendY,
            context.textSize * 0.72,
            status.label,
            status.color,
            true
        )
        legendX = legendX + getTextWidth(context.textSize * 0.72, status.label) + getTextWidth(context.textSize * 0.72, "  ")
    end

    if view.stressHistory ~= nil then
        local historyY = legendY - context.lineHeight * 1.5
        local nameX = context.gridX + cardPadding
        local stressX = context.gridX + context.gridWidth * 0.65
        local shareX = context.gridX + context.gridWidth * 0.85
        local historyColor = {0.72, 0.82, 0.94, 0.96}
        context.queueText(nameX, historyY, context.textSize,
            g_i18n:getText("ads_debug_stress_history_title"), historyColor, true)
        historyY = historyY - context.lineHeight
        context.queueText(nameX, historyY, componentHeaderSize,
            g_i18n:getText("ads_debug_stress_history_factor"), headerColor, true)
        context.queueText(stressX, historyY, componentHeaderSize,
            g_i18n:getText("ads_debug_stress_history_stress"), headerColor, true)
        context.queueText(shareX, historyY, componentHeaderSize,
            g_i18n:getText("ads_debug_stress_history_share"), headerColor, true)
        for _, row in ipairs(view.stressHistory) do
            historyY = historyY - context.lineHeight
            local factorDefinition = ADS_Factors ~= nil and ADS_Factors.DEFINITIONS_BY_ID ~= nil
                and ADS_Factors.DEFINITIONS_BY_ID[row.factorId] or nil
            local name = row.isUnattributed and g_i18n:getText("ads_debug_stress_history_unattributed")
                or (factorDefinition ~= nil and factorDefinition.debugName or row.factorId)
            local nameSize = context.textSize
            local nameWidth = getTextWidth(nameSize, name)
            local nameMaxWidth = stressX - nameX - cardPadding
            if nameWidth > nameMaxWidth then nameSize = nameSize * nameMaxWidth / nameWidth end
            context.queueText(nameX, historyY, nameSize, name, historyColor, false)
            local stressText = string.format("%.3f", row.stress * 100)
            local stressSize = context.textSize
            local stressWidth = getTextWidth(stressSize, stressText)
            local stressMaxWidth = shareX - stressX - cardPadding
            if stressWidth > stressMaxWidth then stressSize = stressSize * stressMaxWidth / stressWidth end
            context.queueText(stressX, historyY, stressSize, stressText, historyColor, false)
            context.queueText(shareX, historyY, context.textSize,
                string.format("%.1f%%", row.share * 100), historyColor, false)
        end
        if #view.stressHistory == 0 then
            context.queueText(nameX, historyY - context.lineHeight, context.textSize,
                g_i18n:getText("ads_debug_stress_history_empty"), historyColor, false)
        end
    end
end

local CONSUMABLE_GRID_COLUMNS = 3

local function buildConsumableDebugView(vehicle, spec)
    spec = spec or (vehicle ~= nil and vehicle.spec_AdvancedDamageSystem) or nil
    if spec == nil or spec.consumables == nil then
        return { sections = {}, entriesById = {}, entryCount = 0, title = "CONSUMABLES" }
    end

    local view = {
        sections = {},
        entriesById = {},
        entryCount = 0
    }

    local consumables = spec.consumables
    local debugData = spec.debugData or {}
    local capabilities = spec.adsVehicleCapabilities or {}
    local fluidCapacities = spec.fluidCapacities or {}

    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local function perHourRate(perIntervalValue)
        return math.max(tonumber(perIntervalValue) or 0, 0) / maintenanceInterval
    end

    local C_CONS = ADS_Config ~= nil and ADS_Config.CONSUMABLES or {}
    local C_MAINT = ADS_Config ~= nil and ADS_Config.MAINTENANCE or {}
    local critGeneral = tonumber(C_MAINT.CONSUMABLE_STATUS_CRITICAL_CONDITION) or 0.50
    local warnGeneral = tonumber(C_MAINT.CONSUMABLE_STATUS_NORMAL_CONDITION) or 0.65
    local critFluidLevel, warnFluidLevel = ADS_Config.getDipstickLevelThresholds()
    local critMotorOilLevel, warnMotorOilLevel = ADS_Config.getDipstickLevelThresholds("motorOil")
    local critFluidQuality = tonumber(C_CONS.MOTOR_OIL_BAD_QUALITY_THRESHOLD) or 0.50
    local warnFluidQuality = warnGeneral
    local critLube = tonumber(C_CONS.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD) or 0.50
    local critBatterySoc = tonumber(C_CONS.BATTERY_DEEP_DISCHARGE_THRESHOLD) or 0.20
    local warnBatterySoc = 0.50

    local function formatCapacity(value)
        local capacity = math.max(tonumber(value) or 0, 0)
        if math.abs(capacity - math.floor(capacity + 0.5)) < 0.001 then
            return string.format("%.0f", capacity)
        end
        return string.format("%.1f", capacity)
    end

    local function registerEntry(section, entry)
        table.insert(section.entries, entry)
        view.entriesById[entry.id] = entry
        if entry.parentId ~= nil and view.entriesById[entry.parentId] == nil then
            view.entriesById[entry.parentId] = entry
        end
        view.entryCount = view.entryCount + 1
    end

    -- 1. MOTOR OIL
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
        and consumables.motorOil ~= nil then

        local motorOil = consumables.motorOil
        local dbg = debugData.engineConsumables or {}
        local levelLossRate = perHourRate(dbg.levelToReducePerInterval)
        local qualityLossRate = perHourRate(dbg.qualityToReducePerInterval)
        local totalLossRate = levelLossRate + qualityLossRate
        local lubricationLevel = math.clamp(tonumber(spec.engineLubricationLevel) or 1.0, 0, 1)

        local section = {
            id = "motorOil",
            title = "MOTOR OIL",
            resource = lubricationLevel,
            ratePerHour = -totalLossRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critLube,
            threshold = critLube,
            entries = {}
        }

        local oilDetailTitle = string.format(
            "MOTOR OIL [%s] | Cap: %s L | Lube: %.1f%% | Level: %.1f%% (-%.1f%%/h) | Quality: %.1f%% (-%.1f%%/h)",
            tostring(motorOil.tier or "ORIGINAL"),
            formatCapacity(fluidCapacities.motorOilLiters),
            lubricationLevel * 100,
            (tonumber(motorOil.level) or 1) * 100,
            levelLossRate * 100,
            (tonumber(motorOil.quality) or 1) * 100,
            qualityLossRate * 100
        )
        local oilDetailLines = {
            string.format(
                "loss/h: level %.1f%% | quality %.1f%% | unfiltered %.1f%% | burn x%.2f | ageing x%.2f",
                levelLossRate * 100,
                qualityLossRate * 100,
                perHourRate(dbg.unfilteredQualityToReducePerInterval) * 100,
                tonumber(dbg.burnMultiplier) or 1,
                tonumber(dbg.wearMultiplier) or 1
            ),
            string.format(
                "inputs: load %.1f%% | temp %.1f C | wear and faults x%.2f | deposits %.3f",
                (tonumber(dbg.motorLoad) or 0) * 100,
                tonumber(dbg.motorTemp) or 0,
                tonumber(dbg.oilConsumptionMultiplier) or 1,
                tonumber(dbg.depositQualityDegradationInfluence) or 0
            ),
            string.format(
                "lubrication: base %.3f | modifier %+.3f | final %.3f | pressure %.2f bar | adequacy %.1f%%",
                tonumber(dbg.engineLubricationBaseLevel) or 1,
                tonumber(dbg.engineLubricationModifier) or 0,
                tonumber(dbg.engineLubricationLevel) or lubricationLevel,
                spec.engineOilPressureBar or 0,
                (spec.engineOilPressureFactor or 0) * 100
            )
        }
        oilDetailLines[#oilDetailLines + 1] = string.format(
            "oil filter: clogging %.1f%% | captured %.0f%% | soot from fuel x%.2f",
            (tonumber(consumables.oilFilter ~= nil and consumables.oilFilter.clogging) or 0) * 100,
            (tonumber(dbg.oilFilterCaptureShare) or 1) * 100,
            tonumber(dbg.fuelContaminationMultiplier) or 1
        )
        local oilStressScales, oilStressAging = ADS_Consumables.getMotorOilEngineStressProfile(vehicle)
        if oilStressScales ~= nil then
            oilDetailLines[#oilDetailLines + 1] = string.format(
                "engine stress: load x%.2f | heat x%.2f | lugging x%.2f | cold x%.2f | oil age x%.2f | stress sens x%.2f",
                (tonumber(oilStressScales.engineLoad) or 1) * oilStressAging,
                (tonumber(oilStressScales.engineOverheat) or 1) * oilStressAging,
                (tonumber(oilStressScales.lugging) or 1) * oilStressAging,
                (tonumber(oilStressScales.coldEngine) or 1) * oilStressAging,
                oilStressAging,
                tonumber(dbg.tierStressSensitivity) or 1
            )
        end

        registerEntry(section, {
            id = "motorOil_level",
            parentId = "motorOil",
            name = "Oil Level",
            condition = math.clamp(tonumber(motorOil.level) or 1.0, 0, 1),
            ratePerHour = -levelLossRate,
            warningThreshold = warnMotorOilLevel,
            criticalThreshold = critMotorOilLevel,
            threshold = critMotorOilLevel,
            detailTitle = oilDetailTitle,
            detailLines = oilDetailLines
        })

        registerEntry(section, {
            id = "motorOil_quality",
            parentId = "motorOil",
            name = "Oil Quality",
            condition = math.clamp(tonumber(motorOil.quality) or 1.0, 0, 1),
            ratePerHour = -qualityLossRate,
            warningThreshold = warnFluidQuality,
            criticalThreshold = critFluidQuality,
            threshold = critFluidQuality,
            detailTitle = oilDetailTitle,
            detailLines = oilDetailLines
        })

        if consumables.oilFilter ~= nil then
            local filterClog = math.clamp(tonumber(consumables.oilFilter.clogging) or 0, 0, 1)
            local filterClogRate = perHourRate(dbg.filterCloggingToAddPerInterval)
            registerEntry(section, {
                id = "oilFilter",
                parentId = "oilFilter",
                name = "Oil Filter",
                condition = 1.0 - filterClog,
                ratePerHour = -filterClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "OIL FILTER | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h clogging",
                    (1.0 - filterClog) * 100,
                    filterClog * 100,
                    filterClogRate * 100
                ),
                detailLines = {
                    string.format("clogging added per h: %.1f%% | unfiltered quality penalty: %.1f%%/h", filterClogRate * 100, perHourRate(dbg.unfilteredQualityToReducePerInterval) * 100),
                    string.format("grade: %s | tier mult: x%.2f", tostring(dbg.oilFilterTier or "ORIGINAL"), tonumber(dbg.oilFilterTierCloggingMultiplier) or 1),
                    "Replace filter at maintenance or full workshop service"
                }
            })
        end

        if consumables.engineDeposits ~= nil then
            local depositsLvl = math.clamp(tonumber(consumables.engineDeposits.level) or 0, 0, 1)
            local deltaPerSec = tonumber(dbg.engineDepositDeltaPerSecond) or 0
            local deltaPerMinPct = deltaPerSec * 60 * 100
            registerEntry(section, {
                id = "engineDeposits",
                parentId = "engineDeposits",
                name = "Deposits",
                condition = 1.0 - depositsLvl,
                ratePerHour = -deltaPerSec * 3600,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                customRateText = math.abs(deltaPerMinPct) < 0.05 and "0.0%/m" or string.format("%+.1f%%/m", deltaPerMinPct),
                customRateColor = deltaPerMinPct > 0.001 and {1.0, 0.56, 0.18, 1} or {0.48, 0.52, 0.58, 0.88},
                detailTitle = string.format(
                    "ENGINE DEPOSITS | Cleanliness: %.1f%% (Deposits: %.1f%%) | Mode: %s | Delta: %+.1f%%/min",
                    (1.0 - depositsLvl) * 100,
                    depositsLvl * 100,
                    tostring(dbg.engineDepositMode or "unknown"),
                    deltaPerMinPct
                ),
                detailLines = {
                    string.format("equivalent idle: %.1f min | oil degradation multiplier: x%.2f", (tonumber(dbg.engineDepositEquivalentSeconds) or 0) / 60, tonumber(dbg.contaminantLoadMultiplier) or 1),
                    "High engine load burns deposits; idle/cold running increases deposits"
                }
            })
        end

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 2. TRANSMISSION OIL
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
        and consumables.transmissionHydraulicOil ~= nil then

        local transOil = consumables.transmissionHydraulicOil
        local dbg = debugData.transmissionHydraulicConsumables or {}
        local levelLossRate = perHourRate(dbg.levelToReducePerInterval)
        local qualityLossRate = perHourRate(dbg.qualityToReducePerInterval)
        local totalLossRate = levelLossRate + qualityLossRate
        local lubricationLevel = math.clamp(tonumber(spec.transmissionHydraulicLubricationLevel) or 1.0, 0, 1)

        local section = {
            id = "transmissionHydraulicOil",
            title = "TRANSMISSION OIL",
            resource = lubricationLevel,
            ratePerHour = -totalLossRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critLube,
            threshold = critLube,
            entries = {}
        }

        -- Beside a separate hydraulic oil (section below) the UTTO serves only the transmission.
        local hasSeparateHydraulicOil = ADS_Consumables.hasSeparateHydraulicOil ~= nil
            and ADS_Consumables.hasSeparateHydraulicOil(vehicle)
        local transDetailTitle = string.format(
            "%s [%s] | Cap: %s L | Lube: %.1f%% | Level: %.1f%% (-%.1f%%/h) | Quality: %.1f%% (-%.1f%%/h)",
            hasSeparateHydraulicOil and "TRANSMISSION OIL (UTTO)" or "TRANSMISSION/HYDRAULIC OIL",
            tostring(transOil.tier or "ORIGINAL"),
            formatCapacity(fluidCapacities.transmissionHydraulicOilLiters),
            lubricationLevel * 100,
            (tonumber(transOil.level) or 1) * 100,
            levelLossRate * 100,
            (tonumber(transOil.quality) or 1) * 100,
            qualityLossRate * 100
        )
        local transDetailLines = {
            string.format(
                "loss/h: level %.1f%% | quality %.1f%% | wear multiplier x%.2f",
                levelLossRate * 100,
                qualityLossRate * 100,
                tonumber(dbg.wearMultiplier) or 1
            ),
            string.format(
                "inputs: load %.3f | temp %.3f | system wear %.3f",
                tonumber(dbg.loadInfluence) or 0,
                tonumber(dbg.tempInfluence) or 0,
                tonumber(dbg.wearInfluence) or 0
            )
        }
        local transFilter = consumables.transmissionHydraulicOilFilter
        transDetailLines[#transDetailLines + 1] = string.format(
            "oil filter: clogging %.1f%% | captured %.0f%% | wear particles from power x%.2f",
            (tonumber(transFilter ~= nil and transFilter.clogging) or 0) * 100,
            (tonumber(dbg.oilFilterCaptureShare) or 1) * 100,
            tonumber(dbg.powerContaminationMultiplier) or 1
        )
        local transStressScales, transStressAging = ADS_Consumables.getOilStressProfile(
            vehicle,
            "transmissionHydraulicOil"
        )
        if transStressScales ~= nil then
            transDetailLines[#transDetailLines + 1] = string.format(
                "component stress: pull x%.2f | trans heat x%.2f | lift x%.2f | cold x%.2f | oil age x%.2f | stress sens x%.2f | heat from %.0f C",
                (tonumber(transStressScales.pullOverload) or 1) * transStressAging,
                (tonumber(transStressScales.transmissionOverheat) or 1) * transStressAging,
                (tonumber(transStressScales.heavyLift) or 1) * transStressAging,
                (tonumber(transStressScales.coldTransmission) or 1) * transStressAging,
                transStressAging,
                tonumber(dbg.tierStressSensitivity) or 1,
                tonumber(dbg.overheatThreshold) or 0
            )
        end

        registerEntry(section, {
            id = "transmissionHydraulicOil_level",
            parentId = "transmissionHydraulicOil",
            name = "Oil Level",
            condition = math.clamp(tonumber(transOil.level) or 1.0, 0, 1),
            ratePerHour = -levelLossRate,
            warningThreshold = warnFluidLevel,
            criticalThreshold = critFluidLevel,
            threshold = critFluidLevel,
            detailTitle = transDetailTitle,
            detailLines = transDetailLines
        })

        registerEntry(section, {
            id = "transmissionHydraulicOil_quality",
            parentId = "transmissionHydraulicOil",
            name = "Oil Quality",
            condition = math.clamp(tonumber(transOil.quality) or 1.0, 0, 1),
            ratePerHour = -qualityLossRate,
            warningThreshold = warnFluidQuality,
            criticalThreshold = critFluidQuality,
            threshold = critFluidQuality,
            detailTitle = transDetailTitle,
            detailLines = transDetailLines
        })

        if consumables.transmissionHydraulicOilFilter ~= nil then
            local filterClog = math.clamp(tonumber(consumables.transmissionHydraulicOilFilter.clogging) or 0, 0, 1)
            local filterClogRate = perHourRate(dbg.filterCloggingToAddPerInterval)
            registerEntry(section, {
                id = "transmissionHydraulicOilFilter",
                parentId = "transmissionHydraulicOilFilter",
                name = "Oil Filter",
                condition = 1.0 - filterClog,
                ratePerHour = -filterClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "TRANSMISSION OIL FILTER | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h clogging",
                    (1.0 - filterClog) * 100,
                    filterClog * 100,
                    filterClogRate * 100
                ),
                detailLines = {
                    string.format("clogging added per h: %.1f%%", filterClogRate * 100),
                    string.format("grade: %s | tier mult: x%.2f", tostring(dbg.oilFilterTier or "ORIGINAL"), tonumber(dbg.oilFilterTierCloggingMultiplier) or 1),
                    hasSeparateHydraulicOil and "Protects gearbox and clutches from debris"
                        or "Protects gearbox, clutches, and hydraulic valves from debris"
                }
            })
        end

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 2b. SEPARATE HYDRAULIC OIL (HVLP)
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
        and consumables.hydraulicOil ~= nil then

        local hydraulicOil = consumables.hydraulicOil
        local dbg = debugData.hydraulicConsumables or {}
        local levelLossRate = perHourRate(dbg.levelToReducePerInterval)
        local qualityLossRate = perHourRate(dbg.qualityToReducePerInterval)
        local lubricationLevel = math.clamp(tonumber(spec.hydraulicLubricationLevel) or 1.0, 0, 1)

        local section = {
            id = "hydraulicOil",
            title = "HYDRAULIC OIL",
            resource = lubricationLevel,
            ratePerHour = -(levelLossRate + qualityLossRate),
            warningThreshold = warnGeneral,
            criticalThreshold = critLube,
            threshold = critLube,
            entries = {}
        }

        local hydraulicDetailTitle = string.format(
            "HYDRAULIC OIL HVLP [%s] | Cap: %s L | Lube: %.1f%% | Level: %.1f%% (-%.1f%%/h) | Quality: %.1f%% (-%.1f%%/h)",
            tostring(hydraulicOil.tier or "ORIGINAL"),
            formatCapacity(fluidCapacities.hydraulicOilLiters),
            lubricationLevel * 100,
            (tonumber(hydraulicOil.level) or 1) * 100,
            levelLossRate * 100,
            (tonumber(hydraulicOil.quality) or 1) * 100,
            qualityLossRate * 100
        )
        local hydraulicDetailLines = {
            string.format(
                "loss/h: level %.1f%% | quality %.1f%% | unfiltered %.1f%% | wear multiplier x%.2f | leaks x%.2f",
                levelLossRate * 100,
                qualityLossRate * 100,
                perHourRate(dbg.unfilteredQualityToReducePerInterval) * 100,
                tonumber(dbg.wearMultiplier) or 1,
                tonumber(dbg.hydraulicConsumptionMultiplier) or 1
            ),
            string.format(
                "inputs: pressure %.2f (load %.3f from %.2f) | oil %.1f C (heat %.3f from %.0f C)",
                tonumber(dbg.pressureRatio) or 0,
                tonumber(dbg.loadInfluence) or 0,
                tonumber(dbg.overloadThreshold) or 0,
                tonumber(dbg.oilTemperature) or 0,
                tonumber(dbg.tempInfluence) or 0,
                tonumber(dbg.overheatThreshold) or 0
            ),
            string.format(
                "filter: clogging %.1f%% | captured %.0f%% | wear particles from pressure x%.2f",
                (tonumber(consumables.hydraulicOilFilter ~= nil and consumables.hydraulicOilFilter.clogging) or 0) * 100,
                (tonumber(dbg.oilFilterCaptureShare) or 1) * 100,
                tonumber(dbg.powerContaminationMultiplier) or 1
            ),
            string.format(
                "viscosity grade x%.2f",
                ADS_Consumables.getHydraulicOilViscosityMultiplier ~= nil
                    and ADS_Consumables.getHydraulicOilViscosityMultiplier(vehicle) or 1
            )
        }
        local hydraulicStressScales, hydraulicStressAging = ADS_Consumables.getOilStressProfile(vehicle, "hydraulicOil")
        if hydraulicStressScales ~= nil then
            hydraulicDetailLines[#hydraulicDetailLines + 1] = string.format(
                "component stress: lift x%.2f | heat x%.2f | cold x%.2f | oil age x%.2f",
                (tonumber(hydraulicStressScales.heavyLift) or 1) * hydraulicStressAging,
                (tonumber(hydraulicStressScales.hydraulicOverheat) or 1) * hydraulicStressAging,
                (tonumber(hydraulicStressScales.coldHydraulicOil) or 1) * hydraulicStressAging,
                hydraulicStressAging
            )
        end

        registerEntry(section, {
            id = "hydraulicOil_level",
            parentId = "hydraulicOil",
            name = "Oil Level",
            condition = math.clamp(tonumber(hydraulicOil.level) or 1.0, 0, 1),
            ratePerHour = -levelLossRate,
            warningThreshold = warnFluidLevel,
            criticalThreshold = critFluidLevel,
            threshold = critFluidLevel,
            detailTitle = hydraulicDetailTitle,
            detailLines = hydraulicDetailLines
        })
        registerEntry(section, {
            id = "hydraulicOil_quality",
            parentId = "hydraulicOil",
            name = "Oil Quality",
            condition = math.clamp(tonumber(hydraulicOil.quality) or 1.0, 0, 1),
            ratePerHour = -qualityLossRate,
            warningThreshold = warnFluidQuality,
            criticalThreshold = critFluidQuality,
            threshold = critFluidQuality,
            detailTitle = hydraulicDetailTitle,
            detailLines = hydraulicDetailLines
        })
        if consumables.hydraulicOilFilter ~= nil then
            local filterClog = math.clamp(tonumber(consumables.hydraulicOilFilter.clogging) or 0, 0, 1)
            local filterClogRate = perHourRate(dbg.filterCloggingToAddPerInterval)
            registerEntry(section, {
                id = "hydraulicOilFilter",
                parentId = "hydraulicOilFilter",
                name = "Oil Filter",
                condition = 1.0 - filterClog,
                ratePerHour = -filterClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "HYDRAULIC OIL FILTER | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h clogging",
                    (1.0 - filterClog) * 100,
                    filterClog * 100,
                    filterClogRate * 100
                ),
                detailLines = {
                    string.format("clogging added per h: %.1f%%", filterClogRate * 100),
                    string.format("grade: %s", tostring(dbg.oilFilterTier or "ORIGINAL")),
                    "Protects the pump, valves and cylinders from debris"
                }
            })
        end

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 3. COOLANT
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
        and consumables.coolant ~= nil then

        local coolant = consumables.coolant
        local dbg = debugData.coolant or {}
        local levelLossRate = perHourRate(dbg.levelToReducePerInterval)
        local qualityLossRate = perHourRate(dbg.qualityToReducePerInterval)
        local overallCondition = math.clamp(math.min(tonumber(coolant.level) or 1.0, tonumber(coolant.quality) or 1.0), 0, 1)

        local section = {
            id = "coolant",
            title = "COOLANT",
            resource = overallCondition,
            ratePerHour = -(levelLossRate + qualityLossRate),
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }

        local coolantDetailTitle = string.format(
            "COOLANT | Cap: %s L | State: %.1f%% | Level: %.1f%% (-%.1f%%/h) | Quality: %.1f%% (-%.1f%%/h)",
            formatCapacity(fluidCapacities.coolantLiters),
            overallCondition * 100,
            (tonumber(coolant.level) or 1) * 100,
            levelLossRate * 100,
            (tonumber(coolant.quality) or 1) * 100,
            qualityLossRate * 100
        )
        local coolantDetailLines = {
            string.format(
                "temp: %.1fC | boil: %.3f | leak: %.3f | sys wear: %.3f | quality mult: x%.2f",
                tonumber(dbg.engineTemperature) or 0,
                tonumber(dbg.boilInfluence) or 0,
                tonumber(dbg.radiatorLeakRate) or 0,
                tonumber(dbg.wearInfluence) or 0,
                tonumber(dbg.qualityMultiplier) or 1
            ),
            string.format(
                "tier: %s | ages from %.0fC (stress sens x%.2f) | boils from %.0fC",
                tostring(dbg.coolantTier or coolant.tier or "ORIGINAL"),
                tonumber(dbg.overheatThreshold) or 0,
                tonumber(dbg.tierStressSensitivity) or 1,
                tonumber(dbg.boilThreshold) or 0
            )
        }

        registerEntry(section, {
            id = "coolant_level",
            parentId = "coolant",
            name = "Cool. Level",
            condition = math.clamp(tonumber(coolant.level) or 1.0, 0, 1),
            ratePerHour = -levelLossRate,
            warningThreshold = warnFluidLevel,
            criticalThreshold = critFluidLevel,
            threshold = critFluidLevel,
            detailTitle = coolantDetailTitle,
            detailLines = coolantDetailLines
        })

        registerEntry(section, {
            id = "coolant_quality",
            parentId = "coolant",
            name = "Cool. Qual.",
            condition = math.clamp(tonumber(coolant.quality) or 1.0, 0, 1),
            ratePerHour = -qualityLossRate,
            warningThreshold = warnFluidQuality,
            criticalThreshold = critFluidQuality,
            threshold = critFluidQuality,
            detailTitle = coolantDetailTitle,
            detailLines = coolantDetailLines
        })

        if capabilities.requiresBlowOut == true or spec.radiatorClogging ~= nil then
            local radClog = math.clamp(tonumber(spec.radiatorClogging) or 0, 0, 1)
            local radDbg = debugData.radiator or {}
            local radClogRate = perHourRate(radDbg.cloggingToAddPerInterval)
            registerEntry(section, {
                id = "radiator",
                parentId = "radiator",
                name = "Radiator",
                condition = 1.0 - radClog,
                ratePerHour = -radClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "RADIATOR CLOGGING | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h",
                    (1.0 - radClog) * 100,
                    radClog * 100,
                    radClogRate * 100
                ),
                detailLines = {
                    vehicle.isServer
                        and string.format("src: %.2f | int: x%.2f (fan %.2f, ram %.2f) | mult: x%.2f", tonumber(radDbg.externalSource or 0) or 0, tonumber(radDbg.internalMultiplier or 0) or 0, tonumber(radDbg.fanSpeed or 0) or 0, tonumber(radDbg.ramAir or 0) or 0, tonumber(radDbg.totalMultiplier or 0) or 0)
                        or "telemetry: server only (host)",
                    "Use service air compressor / blower tool to blow out radiator fins"
                }
            })
        end

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 4. AIR INTAKE
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "airFilter")
        and (consumables.airFilter ~= nil or spec.airIntakeClogging ~= nil) then

        local airFilterDbg = debugData.airFilter or {}
        local airIntakeDbg = debugData.airIntake or {}
        local airFilterClogRate = perHourRate(airFilterDbg.cloggingToAddPerInterval)
        local airIntakeClogRate = perHourRate(airIntakeDbg.cloggingToAddPerInterval)
        local airSupplyLevel = math.clamp(tonumber(spec.engineAirSupplyLevel) or 1.0, 0, 1)
        local filterClogForSupply = (consumables.airFilter ~= nil and consumables.airFilter.installed ~= false)
            and math.clamp(tonumber(consumables.airFilter.clogging) or 0, 0, 1) or 0
        local intakeClogForSupply = (capabilities.requiresBlowOut == true)
            and math.clamp(tonumber(spec.airIntakeClogging) or 0, 0, 1) or 0
        local dominantAirRate
        if intakeClogForSupply > filterClogForSupply then
            dominantAirRate = airIntakeClogRate
        elseif filterClogForSupply > intakeClogForSupply then
            dominantAirRate = airFilterClogRate
        else
            dominantAirRate = math.max(airFilterClogRate, airIntakeClogRate)
        end

        local section = {
            id = "airIntake",
            title = "AIR INTAKE",
            resource = airSupplyLevel,
            ratePerHour = -dominantAirRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }

        if consumables.airFilter ~= nil then
            local filterClog = math.clamp(tonumber(consumables.airFilter.clogging) or 0, 0, 1)
            local permanentClog = math.clamp(tonumber(consumables.airFilter.permanentClogging) or 0, 0, 1)
            local permanentClogRate = perHourRate(airFilterDbg.permanentCloggingToAddPerInterval)
            registerEntry(section, {
                id = "airFilter",
                parentId = "airFilter",
                name = "AF Current",
                condition = 1.0 - filterClog,
                ratePerHour = -airFilterClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "AIR FILTER CURRENT CLOGGING | Cleanliness: %.1f%% (Clog: %.1f%%) | Supply: %.1f%% | Rate: +%.1f%%/h",
                    (1.0 - filterClog) * 100,
                    filterClog * 100,
                    airSupplyLevel * 100,
                    airFilterClogRate * 100
                ),
                detailLines = {
                    vehicle.isServer
                        and string.format("src: %.2f | int: x%.2f (rpm %.2f, load %.2f) | tier: %s x%.2f | mult: x%.2f", tonumber(airFilterDbg.externalSource or 0) or 0, tonumber(airFilterDbg.internalMultiplier or 0) or 0, tonumber(airFilterDbg.rpmRatio or 0) or 0, tonumber(airFilterDbg.motorLoad or 0) or 0, tostring(airFilterDbg.airFilterTier or "ORIGINAL"), tonumber(airFilterDbg.tierCloggingMultiplier or 1) or 1, tonumber(airFilterDbg.totalMultiplier or 0) or 0)
                        or "telemetry: server only (host)",
                    "Clogged air filter restricts engine intake airflow, reducing torque and increasing fuel burn"
                }
            })

            registerEntry(section, {
                id = "airFilterPermanent",
                parentId = "airFilterPermanent",
                name = "AF Permanent",
                condition = 1.0 - permanentClog,
                ratePerHour = -permanentClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "AIR FILTER PERMANENT CLOGGING | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h",
                    (1.0 - permanentClog) * 100,
                    permanentClog * 100,
                    permanentClogRate * 100
                ),
                detailLines = {
                    "Permanent contamination accumulates at the base rate and is reset by replacement"
                }
            })
        end

        if capabilities.requiresBlowOut == true or spec.airIntakeClogging ~= nil then
            local intakeClog = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0, 1)
            local intakeClogRate = perHourRate(airIntakeDbg.cloggingToAddPerInterval)
            registerEntry(section, {
                id = "airIntake",
                parentId = "airIntake",
                name = "Intake Screen",
                condition = 1.0 - intakeClog,
                ratePerHour = -intakeClogRate,
                warningThreshold = warnGeneral,
                criticalThreshold = critGeneral,
                threshold = critGeneral,
                detailTitle = string.format(
                    "AIR INTAKE SCREEN | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h",
                    (1.0 - intakeClog) * 100,
                    intakeClog * 100,
                    intakeClogRate * 100
                ),
                detailLines = {
                    vehicle.isServer
                        and string.format("src: %.2f | int: x%.2f (eng %.2f, ram %.2f) | mult: x%.2f", tonumber(airIntakeDbg.externalSource or 0) or 0, tonumber(airIntakeDbg.internalMultiplier or 0) or 0, tonumber(airIntakeDbg.engineAirflow or 0) or 0, tonumber(airIntakeDbg.ramAir or 0) or 0, tonumber(airIntakeDbg.totalMultiplier or 0) or 0)
                        or "telemetry: server only (host)",
                    "Clean with manual blower or compressed air line"
                }
            })
        end

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 5. FUEL SYSTEM
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "fuelFilter")
        and consumables.fuelFilter ~= nil then

        local fuelFilter = consumables.fuelFilter
        local dbg = debugData.fuelFilter or {}
        local filterClog = math.clamp(tonumber(fuelFilter.clogging) or 0, 0, 1)
        local filterClogRate = perHourRate(dbg.cloggingToAddPerInterval)

        local section = {
            id = "fuelFilter",
            title = "FUEL SYSTEM",
            resource = 1.0 - filterClog,
            ratePerHour = -filterClogRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }

        registerEntry(section, {
            id = "fuelFilter",
            parentId = "fuelFilter",
            name = "Fuel Filter",
            condition = 1.0 - filterClog,
            ratePerHour = -filterClogRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            detailTitle = string.format(
                "FUEL FILTER | Cleanliness: %.1f%% (Clog: %.1f%%) | Rate: +%.1f%%/h",
                (1.0 - filterClog) * 100,
                filterClog * 100,
                filterClogRate * 100
            ),
            detailLines = {
                string.format("consumption: ratio %.1f%% | fuel dirt x%.2f | mult: x%.2f", (tonumber(dbg.currentFuelUsageRatio) or 0) * 100, tonumber(dbg.consumptionFactor) or 1, tonumber(dbg.totalMultiplier) or 1),
                string.format("grade: %s | tier mult: x%.2f", tostring(dbg.fuelFilterTier or "ORIGINAL"), tonumber(dbg.tierCloggingMultiplier or 1) or 1)
            }
        })

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 6. BATTERY
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "battery")
        and consumables.battery ~= nil then

        local battery = consumables.battery
        local dbg = debugData.batteryConsumable or {}
        local health = math.clamp(tonumber(battery.health) or 1.0, 0, 1)
        local healthLossRate = perHourRate(dbg.healthToReducePerInterval)
        local soc = math.clamp(tonumber(dbg.soc) or 1.0, 0, 1)

        local section = {
            id = "battery",
            title = "BATTERY",
            resource = health,
            ratePerHour = -healthLossRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }

        local tier = battery.tier or dbg.tier or "ORIGINAL"
        local batteryDetailTitle = string.format(
            "BATTERY [%s] | Health: %.1f%% (-%.1f%%/h) | SoC: %.1f%% | Mode: %s | Temp: %.1fC",
            tier,
            health * 100,
            healthLossRate * 100,
            soc * 100,
            dbg.isActive == true and "active" or "passive",
            tonumber(dbg.batteryTempC) or 0
        )
        local batteryDetailLines = {
            string.format("tier: %s (deg: x%.2f, deep dis: x%.2f, vib: x%.2f, heat: x%.2f) | base: %.3f | deep dis: x%.2f | overheat: %.3f | vib: %.3f | mult: x%.2f",
                tier,
                tonumber(dbg.tierDegradationMult) or 1,
                tonumber(dbg.tierDeepDischargeMult) or 1,
                tonumber(dbg.tierVibrationMult) or 1,
                tonumber(dbg.tierOverheatMult) or 1,
                tonumber(dbg.baseDegradationRate) or 0,
                tonumber(dbg.deepDischargeMultiplier) or 1,
                tonumber(dbg.overheatInfluence) or 0,
                tonumber(dbg.vibrationInfluence) or 0,
                tonumber(dbg.totalMultiplier) or 1
            ),
            "Deep discharge and extreme cold/heat accelerate lead-acid battery degradation"
        }

        registerEntry(section, {
            id = "battery",
            parentId = "battery",
            name = "Health",
            condition = health,
            ratePerHour = -healthLossRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            detailTitle = batteryDetailTitle,
            detailLines = batteryDetailLines
        })

        registerEntry(section, {
            id = "battery_soc",
            parentId = "battery",
            name = "SoC",
            condition = soc,
            ratePerHour = 0,
            warningThreshold = warnBatterySoc,
            criticalThreshold = critBatterySoc,
            threshold = critBatterySoc,
            customRateText = dbg.isActive == true and "active" or "idle",
            customRateColor = dbg.isActive == true and {0.42, 0.76, 1.0, 1} or {0.48, 0.52, 0.58, 0.88},
            detailTitle = batteryDetailTitle,
            detailLines = batteryDetailLines
        })

        section.lineCount = 3 + #section.entries
        table.insert(view.sections, section)
    end

    -- 7. LUBRICATION POINTS
    if ADS_Consumables ~= nil and ADS_Consumables.getLowestSupportedLubricationLevel ~= nil then
        local lubPointsDbg = debugData.lubricationPoints or {}
        local lowestLubLevel = ADS_Consumables.getLowestSupportedLubricationLevel(vehicle)
        local lowestLub = math.clamp(tonumber(lowestLubLevel) or 1.0, 0, 1)
        local lubSection = {
            id = "lubricationPoints",
            title = "LUBRICATION POINTS",
            resource = lowestLub,
            ratePerHour = 0,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }
        local maxLubRate = 0

        local function checkLubPoint(capKey, consKey, dbgKey, displayName)
            if capabilities[capKey] == true and consumables[consKey] ~= nil then
                local pDbg = lubPointsDbg[dbgKey] or {}
                local pLevel = math.clamp(tonumber(consumables[consKey].level) or 1.0, 0, 1)
                local pRate = perHourRate(pDbg.levelToReducePerInterval)
                maxLubRate = math.max(maxLubRate, pRate)

                local envDesc = pDbg.isUnderRoof and "roof (0.5x)" or (pDbg.isWet and "rain (2.0x)" or "open (1.0x)")
                local actDesc = pDbg.isActive and "active (2.0x)" or "idle (1.0x)"
                if pDbg.mode ~= nil then
                    envDesc = string.format("%s (%.2fx)", pDbg.isWet and "rain" or "dry", tonumber(pDbg.envMultiplier) or 1)
                    actDesc = string.format("%s (%.3fx)", pDbg.mode, tonumber(pDbg.activeMultiplier) or 1)
                end
                registerEntry(lubSection, {
                    id = consKey,
                    parentId = consKey,
                    name = displayName,
                    condition = pLevel,
                    ratePerHour = -pRate,
                    warningThreshold = warnGeneral,
                    criticalThreshold = critGeneral,
                    threshold = critGeneral,
                    detailTitle = string.format(
                        "GREASE POINT: %s | Level: %.1f%% (-%.1f%%/h) | Mult: x%.2f",
                        displayName,
                        pLevel * 100,
                        pRate * 100,
                        tonumber(pDbg.totalMultiplier) or 1
                    ),
                    detailLines = {
                        string.format("base: %.2f | mult: x%.2f (%s, %s)", tonumber(pDbg.baseRate) or 0, tonumber(pDbg.totalMultiplier) or 1, envDesc, actDesc),
                        "Use grease gun to replenish lubrication and prevent joint / bushing wear"
                    }
                })
            end
        end

        checkLubPoint("frontAxleSteeringLubricationEnabled", "chassisLubrication", "chassis", "Chassis")
        checkLubPoint("hitchLubricationEnabled", "hitchLubrication", "hitch", "Rear Hitch")
        checkLubPoint("ptoLubricationEnabled", "ptoLubrication", "pto", "PTO Driveshaft")
        if capabilities.harvestProfile and ADS_Consumables.hasSplitHarvestGrease(vehicle) then
            for _, key in ipairs(ADS_Consumables.HARVEST_LUBRICATION_KEYS) do
                local component = ADS_Consumables.getHarvestLubricationComponent(vehicle, key)
                if component then checkLubPoint("workUnitLubricationEnabled", key, key, component) end
            end
        else
            checkLubPoint("workUnitLubricationEnabled", "workUnitLubrication", "workUnit", "Work Unit")
        end
        checkLubPoint("loaderEquipmentLubricationEnabled", "loaderLubrication", "loader", "Loader")

        if #lubSection.entries > 0 then
            lubSection.ratePerHour = -maxLubRate
            lubSection.lineCount = 3 + #lubSection.entries
            table.insert(view.sections, lubSection)
        end
    end

    view.title = "CONSUMABLES"
    return view
end

local function buildImplementConsumableDebugView(implVehicle, implSpec, implKey)
    if implVehicle == nil or implSpec == nil or implSpec.consumables == nil
        or ADS_Consumables == nil or ADS_Consumables.getConsumableState == nil then
        return {sections = {}, entriesById = {}, entryCount = 0, title = "CONSUMABLES", summary = ""}
    end

    local view = {
        sections = {},
        entriesById = {},
        entryCount = 0
    }

    local debugData = implSpec.debugData or {}
    local lubPointsDbg = debugData.lubricationPoints or {}
    local fastenersDbg = debugData.implementFasteners or {}

    local maintenanceInterval = math.max(
        tonumber(ADS_Config ~= nil and ADS_Config.getConsumablesWearIntervalHours ~= nil
            and ADS_Config.getConsumablesWearIntervalHours() or 5) or 5,
        0.0001
    )
    local function perHourRate(perIntervalValue)
        return math.max(tonumber(perIntervalValue) or 0, 0) / maintenanceInterval
    end

    local C_MAINT = ADS_Config ~= nil and ADS_Config.MAINTENANCE or {}
    local critGeneral = tonumber(C_MAINT.CONSUMABLE_STATUS_CRITICAL_CONDITION) or 0.50
    local warnGeneral = tonumber(C_MAINT.CONSUMABLE_STATUS_NORMAL_CONDITION) or 0.65
    local idPrefix = tostring(implKey or "impl") .. ":"
    local summaryParts = {}

    local function registerEntry(section, entry)
        table.insert(section.entries, entry)
        view.entriesById[entry.id] = entry
        view.entryCount = view.entryCount + 1
    end

    local function formatGreaseMix(state)
        local shares = state ~= nil and type(state.greaseShares) == "table" and state.greaseShares or nil
        if shares == nil then
            return tostring(state ~= nil and state.tier or "-")
        end
        local items = {}
        local order = ADS_Consumables.GREASE_TYPES or {"LIZARD", "ORIGINAL", "PREMIUM"}
        for _, greaseType in ipairs(order) do
            local share = tonumber(shares[greaseType]) or 0
            if share >= 0.005 then
                table.insert(items, {tier = greaseType, share = share})
            end
        end
        table.sort(items, function(a, b) return a.share > b.share end)
        local formatted = {}
        for _, item in ipairs(items) do
            table.insert(formatted, string.format("%s %.0f%%", tostring(item.tier), item.share * 100))
        end
        return #formatted > 0 and table.concat(formatted, "/") or tostring(state ~= nil and state.tier or "-")
    end

    local function formatChannels(channels)
        if type(channels) ~= "table" then
            return nil
        end
        local parts = {}
        for key, value in pairs(channels) do
            if type(value) == "number" and math.abs(value) > 0.0001 then
                table.insert(parts, string.format("%s=%.2f", tostring(key), value))
            end
        end
        if #parts == 0 then
            return nil
        end
        table.sort(parts)
        return table.concat(parts, ", ")
    end

    -- 1. IMPLEMENT LUBRICATION POINTS
    local lubSection = {
        id = idPrefix .. "lubricationPoints",
        title = "LUBRICATION POINTS",
        resource = 1.0,
        ratePerHour = 0,
        warningThreshold = warnGeneral,
        criticalThreshold = critGeneral,
        threshold = critGeneral,
        entries = {}
    }
    local lowestLub = 1.0
    local maxLubRate = 0

    local function addImplementLubPoint(consKey, dbgKey, displayName, shortTag)
        local state = ADS_Consumables.getConsumableState(implVehicle, consKey)
        if state == nil then return end
        local pDbg = lubPointsDbg[dbgKey] or {}
        local pLevel = math.clamp(tonumber(state.level) or 1.0, 0, 1)
        local pRate = perHourRate(pDbg.levelToReducePerInterval)
        lowestLub = math.min(lowestLub, pLevel)
        maxLubRate = math.max(maxLubRate, pRate)
        table.insert(summaryParts, string.format("%s=%.0f%%", shortTag, pLevel * 100))

        local envDesc = pDbg.isUnderRoof and "roof" or (pDbg.isWet and "rain" or "dry")
        if pDbg.envMultiplier ~= nil then
            envDesc = string.format("%s %.2fx", envDesc, tonumber(pDbg.envMultiplier) or 1)
        end
        local actDesc = pDbg.mode ~= nil
            and string.format("%s %.2fx", tostring(pDbg.mode), tonumber(pDbg.activeMultiplier) or 1)
            or (pDbg.isActive and "active" or "idle")
        local channelSummary = formatChannels(pDbg.channels)
        local secondLine = string.format(
            "last serviced: %.1f h%s",
            tonumber(state.lastReplacementOperatingHours) or 0,
            channelSummary ~= nil and (" | " .. channelSummary) or ""
        )

        registerEntry(lubSection, {
            id = idPrefix .. consKey,
            name = displayName,
            condition = pLevel,
            ratePerHour = -pRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            detailTitle = string.format(
                "GREASE: %s | Level: %.1f%% (-%.1f%%/h) | Mult: x%.2f | Mix: %s",
                displayName,
                pLevel * 100,
                pRate * 100,
                tonumber(pDbg.totalMultiplier) or 1,
                formatGreaseMix(state)
            ),
            detailLines = {
                string.format(
                    "base: %.2f | mult: x%.2f (env: %s | act: %s)",
                    tonumber(pDbg.baseRate) or 0,
                    tonumber(pDbg.totalMultiplier) or 1,
                    envDesc,
                    actDesc
                ),
                secondLine
            }
        })
    end

    addImplementLubPoint("implementJointLubrication", "implementJoint", "Joints", "jnt")
    addImplementLubPoint("implementBearingLubrication", "implementBearing", "Bearings", "brg")

    if #lubSection.entries > 0 then
        lubSection.resource = lowestLub
        lubSection.ratePerHour = -maxLubRate
        lubSection.lineCount = 3 + #lubSection.entries
        table.insert(view.sections, lubSection)
    end

    -- 2. IMPLEMENT BOLTED FASTENERS
    local fastenersKey = ADS_Consumables.IMPLEMENT_FASTENERS_KEY
    local fState = ADS_Consumables.getConsumableState(implVehicle, fastenersKey)
    if fState ~= nil then
        local fLevel = math.clamp(tonumber(fState.level) or 1.0, 0, 1)
        local fRate = perHourRate(fastenersDbg.levelToReducePerInterval)
        table.insert(summaryParts, string.format("bolts=%.0f%%", fLevel * 100))

        local fastenersSection = {
            id = idPrefix .. "fasteners",
            title = "BOLTED FASTENERS",
            resource = fLevel,
            ratePerHour = -fRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            entries = {}
        }
        registerEntry(fastenersSection, {
            id = idPrefix .. fastenersKey,
            name = "Fasteners",
            condition = fLevel,
            ratePerHour = -fRate,
            warningThreshold = warnGeneral,
            criticalThreshold = critGeneral,
            threshold = critGeneral,
            detailTitle = string.format(
                "FASTENERS: Tightness: %.1f%% (-%.1f%%/h) | Mult: x%.2f (%s)",
                fLevel * 100,
                fRate * 100,
                tonumber(fastenersDbg.totalMultiplier) or 0,
                tostring(fastenersDbg.mode or "idle")
            ),
            detailLines = {
                string.format(
                    "base: %.2f | mult: x%.2f (selfAccel: x%.2f, act: x%.2f)",
                    tonumber(fastenersDbg.baseRate) or 0,
                    tonumber(fastenersDbg.totalMultiplier) or 0,
                    tonumber(fastenersDbg.envMultiplier) or 1,
                    tonumber(fastenersDbg.activeMultiplier) or 0
                ),
                string.format(
                    "last tightened: %.1f h | LMB hold: Ratchet (8s) or Impact Wrench (4s)",
                    tonumber(fState.lastReplacementOperatingHours) or 0
                )
            }
        })
        fastenersSection.lineCount = 3 + #fastenersSection.entries
        table.insert(view.sections, fastenersSection)
    end

    view.summary = table.concat(summaryParts, " | ")
    view.title = "CONSUMABLES"
    return view
end

local function buildConsumableGridLayout(view, lineHeight, columns)
    local layout = {
        columns = columns or CONSUMABLE_GRID_COLUMNS,
        gapX = 0.008,
        rowGap = lineHeight * 0.5,
        detailGap = lineHeight * 0.5,
        rows = {},
        gridHeight = 0,
        detailLineCount = 4
    }
    for index, section in ipairs(view.sections) do
        local rowIndex = math.floor((index - 1) / layout.columns) + 1
        local columnIndex = ((index - 1) % layout.columns) + 1
        local row = layout.rows[rowIndex]
        if row == nil then
            row = {sections = {}, lineCount = 0}
            layout.rows[rowIndex] = row
        end
        row.sections[columnIndex] = section
        row.lineCount = math.max(row.lineCount, section.lineCount)
    end
    for rowIndex, row in ipairs(layout.rows) do
        layout.gridHeight = layout.gridHeight + row.lineCount * lineHeight
        if rowIndex < #layout.rows then
            layout.gridHeight = layout.gridHeight + layout.rowGap
        end
    end
    layout.totalHeight = #view.sections > 0
        and layout.gridHeight + layout.detailGap + layout.detailLineCount * lineHeight
        or 0
    return layout
end

local function drawConsumableGrid(context, view, layout)
    local cardWidth = (
        context.gridWidth - (layout.columns - 1) * layout.gapX
    ) / layout.columns
    local padding = 0.003
    local barWidth = cardWidth * 0.14
    local barHeight = context.lineHeight * 0.20
    local systemBarWidth = 0.030
    local systemBarHeight = context.lineHeight * 0.22
    local markerWidth = 0.0009
    local rowTopY = context.topY

    local colStateOffset = cardWidth * 0.38
    local colRateOffset = cardWidth * 0.56
    local subHeaderSize = context.textSize * 0.82
    local subHeaderColor = {0.50, 0.56, 0.64, 0.95}

    local function getConsumableStatusColor(value, warningThreshold, criticalThreshold)
        local val = math.clamp(tonumber(value) or 0, 0, 1)
        local crit = criticalThreshold or 0.50
        local warn = warningThreshold or 0.65
        if val < crit then
            return {1.0, 0.24, 0.20, 1}
        elseif val < warn then
            return {1.0, 0.86, 0.30, 1}
        end
        return {0.82, 0.92, 1.0, 1}
    end

    local function getEntryColor(entry)
        if entry == nil then
            return {0.82, 0.92, 1.0, 1}
        end
        return getConsumableStatusColor(
            entry.condition,
            entry.warningThreshold or 0.65,
            entry.criticalThreshold or entry.threshold or 0.50
        )
    end

    local function getSectionColor(section)
        if section == nil then
            return {0.82, 0.92, 1.0, 1}
        end
        return getConsumableStatusColor(
            section.resource,
            section.warningThreshold or 0.65,
            section.criticalThreshold or section.threshold or 0.50
        )
    end

    for rowIndex, row in ipairs(layout.rows) do
        for columnIndex = 1, layout.columns do
            local section = row.sections[columnIndex]
            if section ~= nil then
                local cardX = context.gridX + (columnIndex - 1) * (cardWidth + layout.gapX)
                local cardHeight = section.lineCount * context.lineHeight
                context.queueRectangle(
                    cardX,
                    rowTopY - cardHeight + context.lineHeight * 0.12,
                    cardWidth,
                    cardHeight + context.lineHeight * 0.08,
                    {0.06, 0.08, 0.11, 0.20}
                )

                -- Header: Title (left)
                local titleY = rowTopY - context.lineHeight * 0.55
                context.queueText(
                    cardX + padding,
                    titleY,
                    context.headerSize or context.textSize,
                    string.upper(section.title),
                    {1, 1, 1, 1},
                    true
                )

                -- Header: Progress bar (right)
                local systemColor = getSectionColor(section)
                local systemBarX = cardX + cardWidth - padding - systemBarWidth
                local systemBarY = rowTopY - context.lineHeight * 0.84
                context.queueRectangle(
                    systemBarX,
                    systemBarY,
                    systemBarWidth,
                    systemBarHeight,
                    {0.13, 0.14, 0.17, 0.95}
                )
                context.queueRectangle(
                    systemBarX,
                    systemBarY,
                    systemBarWidth * math.clamp(section.resource, 0, 1),
                    systemBarHeight,
                    systemColor
                )
                local systemThreshold = section.criticalThreshold or section.threshold or 0.50
                if systemThreshold ~= nil and systemThreshold > 0 and systemThreshold < 1 then
                    local markerOffset = math.clamp(
                        systemBarWidth * systemThreshold - markerWidth * 0.5,
                        0,
                        systemBarWidth - markerWidth
                    )
                    context.queueRectangle(
                        systemBarX + markerOffset,
                        systemBarY - systemBarHeight * 0.60,
                        markerWidth,
                        systemBarHeight * 2.20,
                        {0.86, 0.92, 1.0, 0.95}
                    )
                end

                -- Header: Value + instant loss in parentheses (left of progress bar)
                local systemValueText = ""
                local ratePct = math.abs((section.ratePerHour or 0) * 100)
                if ratePct >= 0.05 then
                    systemValueText = string.format("%.1f%% (-%.1f%%/h)", section.resource * 100, ratePct)
                else
                    systemValueText = string.format("%.1f%%", section.resource * 100)
                end
                local systemValueSize = context.textSize * 0.92
                local systemValueWidth = getTextWidth(systemValueSize, systemValueText)
                local systemValueY = systemBarY + (systemBarHeight + systemValueSize) * 0.5
                context.queueText(
                    systemBarX - systemValueWidth - 0.006,
                    systemValueY,
                    systemValueSize,
                    systemValueText,
                    systemColor,
                    true
                )

                -- Horizontal divider line
                context.queueRectangle(
                    cardX + padding,
                    rowTopY - context.lineHeight * 1.50,
                    cardWidth - padding * 2,
                    context.lineHeight * 0.10,
                    {0.34, 0.37, 0.42, 0.90}
                )

                -- Sub-headers: PARAM, STATE%, RATE/H, BAR
                local lineY = rowTopY - context.lineHeight * 1.78
                context.queueText(cardX + padding, lineY, subHeaderSize, "PARAM", subHeaderColor, true)
                context.queueText(cardX + colStateOffset, lineY, subHeaderSize, "STATE%", subHeaderColor, true)
                context.queueText(cardX + colRateOffset, lineY, subHeaderSize, "RATE/H", subHeaderColor, true)
                context.queueText(cardX + cardWidth - padding - barWidth, lineY, subHeaderSize, "BAR", subHeaderColor, true)

                -- Entries under the line
                lineY = lineY - context.lineHeight
                for _, entry in ipairs(section.entries) do
                    local color = getEntryColor(entry)
                    local isSelected = (entry.id == context.self.debugSelectedConsumableId)
                        or (entry.parentId ~= nil and entry.parentId == context.self.debugSelectedConsumableId)

                    context.registerButton(
                        "consumable:" .. tostring(entry.id),
                        cardX,
                        lineY - context.lineHeight * 0.82,
                        cardWidth,
                        context.lineHeight * 0.92,
                        "consumable",
                        entry.id
                    )
                    if isSelected then
                        context.queueRectangle(
                            cardX,
                            lineY - context.lineHeight * 0.82,
                            cardWidth,
                            context.lineHeight * 0.92,
                            {0.24, 0.55, 0.90, 0.18}
                        )
                    end

                    -- Parameter name
                    context.queueText(cardX + padding, lineY, context.textSize, entry.name, color, false)

                    -- State %
                    context.queueText(
                        cardX + colStateOffset,
                        lineY,
                        context.textSize,
                        string.format("%.1f%%", entry.condition * 100),
                        color,
                        false
                    )

                    -- Rate: 1 decimal digit, no -0.0% artifacts
                    local rateText = "0.0%/h"
                    local rateColor = {0.48, 0.52, 0.58, 0.88}
                    if entry.customRateText ~= nil then
                        rateText = entry.customRateText
                        rateColor = entry.customRateColor or color
                    else
                        local ratePct = (entry.ratePerHour or 0) * 100
                        if math.abs(ratePct) >= 0.05 then
                            rateText = string.format("%+.1f%%/h", ratePct)
                            rateColor = color
                        end
                    end
                    context.queueText(
                        cardX + colRateOffset,
                        lineY,
                        context.textSize,
                        rateText,
                        rateColor,
                        false
                    )

                    -- Progress bar
                    local entryBarX = cardX + cardWidth - padding - barWidth
                    local entryBarY = lineY - context.lineHeight * 0.55
                    context.queueRectangle(entryBarX, entryBarY, barWidth, barHeight, {0.13, 0.14, 0.17, 0.95})
                    context.queueRectangle(entryBarX, entryBarY, barWidth * math.clamp(entry.condition, 0, 1), barHeight, color)

                    local entryThreshold = entry.criticalThreshold or entry.threshold or 0.50
                    if entryThreshold ~= nil and entryThreshold > 0 and entryThreshold < 1 then
                        local markerOffset = math.clamp(
                            barWidth * entryThreshold - markerWidth * 0.5,
                            0,
                            barWidth - markerWidth
                        )
                        context.queueRectangle(
                            entryBarX + markerOffset,
                            entryBarY - barHeight * 0.60,
                            markerWidth,
                            barHeight * 2.20,
                            {0.86, 0.92, 1.0, 0.95}
                        )
                    end

                    lineY = lineY - context.lineHeight
                end
            end
        end
        rowTopY = rowTopY - row.lineCount * context.lineHeight
        if rowIndex < #layout.rows then
            rowTopY = rowTopY - layout.rowGap
        end
    end

    -- Bottom Diagnostics Area
    local selectedEntry = view.entriesById[context.self.debugSelectedConsumableId]
    local detailLines = {}
    local detailColor = {0.46, 0.49, 0.54, 0.82}

    if selectedEntry ~= nil then
        detailLines[1] = selectedEntry.detailTitle or string.format(
            "%s | condition %.1f%% | rate %+.1f%%/h",
            selectedEntry.name,
            selectedEntry.condition * 100,
            (selectedEntry.ratePerHour or 0) * 100
        )
        for index, line in ipairs(selectedEntry.detailLines or {}) do
            if index < layout.detailLineCount then
                table.insert(detailLines, line)
            end
        end
        detailColor = getEntryColor(selectedEntry)
    else
        table.insert(detailLines, "Click a consumable parameter to show its diagnostics")
    end

    local detailY = context.topY - layout.gridHeight - layout.detailGap
    for index, line in ipairs(detailLines) do
        local size = context.textSize
        local width = getTextWidth(size, line)
        if width > context.gridWidth and width > 0 then
            size = size * context.gridWidth / width
        end
        context.queueText(
            context.gridX + padding,
            detailY - (index - 1) * context.lineHeight,
            size,
            line,
            index == 1 and detailColor or {0.72, 0.82, 0.94, 0.96},
            false
        )
    end
end

local function getTemperatureStatusColor(entry)
    if entry.temperature >= entry.criticalTemperature then
        return {1.0, 0.24, 0.18, 1}
    elseif entry.temperature >= entry.warningTemperature then
        return {1.0, 0.68, 0.18, 1}
    elseif entry.balance > 0.05 then
        return {1.0, 0.86, 0.30, 1}
    end
    return {0.42, 0.76, 1.0, 1}
end

-- Every system on one row of cards (engine, transmission, separate hydraulic
-- oil); wraps only past TEMPERATURE_CARD_MAX_COLUMNS.
local TEMPERATURE_CARD_MAX_COLUMNS = 4
local function getTemperatureCardColumns(entryCount)
    return math.clamp(entryCount, 1, TEMPERATURE_CARD_MAX_COLUMNS)
end

local function buildTemperatureDebugView(vehicle, selectedId)
    local view = {entries = {}, entriesById = {}, totalHeight = 0}
    local entries = ADS_Thermal ~= nil and ADS_Thermal.getDebugDisplayEntries ~= nil
        and ADS_Thermal.getDebugDisplayEntries(vehicle)
        or {}
    for _, entry in ipairs(entries) do
        entry.color = getTemperatureStatusColor(entry)
        view.entriesById[entry.id] = entry
        table.insert(view.entries, entry)
        view.maximumFactorCount = math.max(
            tonumber(view.maximumFactorCount) or 0,
            #entry.heatSources,
            #entry.coolingSources
        )
        view.extraControllerCount = math.max(
            tonumber(view.extraControllerCount) or 0,
            #(entry.extraControllers or {})
        )
    end
    view.extraControllerCount = tonumber(view.extraControllerCount) or 0
    view.cardLineCount = 8.7
        + (tonumber(view.maximumFactorCount) or 0) * 0.86
        + view.extraControllerCount * 0.80
    -- Diagnostics of the selected card are listed below the cards.
    view.selectedEntry = selectedId ~= nil and view.entriesById[selectedId] or nil
    view.detailLines = {}
    if view.selectedEntry ~= nil then
        view.detailLines[1] = string.format(
            "%s | %.1f C (raw %.1f C)",
            string.upper(tostring(view.selectedEntry.debugName or view.selectedEntry.id)),
            tonumber(view.selectedEntry.temperature) or 0,
            tonumber(view.selectedEntry.rawTemperature) or 0
        )
        for _, line in ipairs(view.selectedEntry.detailLines or {}) do
            table.insert(view.detailLines, line)
        end
    elseif #view.entries > 0 then
        view.detailLines[1] = "Click a temperature card to show its diagnostics"
    end
    view.detailLineCount = #view.detailLines
    view.title = "TEMPERATURES"
    view.columns = getTemperatureCardColumns(#view.entries)
    return view
end

local function drawTemperatureCards(context, view)
    local columns = view.columns or getTemperatureCardColumns(#view.entries)
    local gapX = 0.008
    local cardWidth = (context.gridWidth - gapX) / columns
    local lineHeight = context.lineHeight
    local cardHeight = lineHeight * view.cardLineCount
    for index, entry in ipairs(view.entries) do
        local column = ((index - 1) % columns) + 1
        local row = math.floor((index - 1) / columns)
        local cardX = context.gridX + (column - 1) * (cardWidth + gapX)
        local cardTop = context.topY - row * (cardHeight + lineHeight * 0.5)
        local cardY = cardTop - cardHeight
        local color = entry.color
        local selected = entry.id == context.self.debugSelectedTemperatureId
        context.queueRectangle(cardX, cardY, cardWidth, cardHeight, {0.06, 0.08, 0.11, 0.26})
        context.registerButton(
            "temperature:" .. tostring(entry.id),
            cardX,
            cardY,
            cardWidth,
            cardHeight,
            "temperature",
            entry.id
        )
        if selected then
            context.queueRectangle(cardX, cardY, cardWidth, cardHeight, {0.24, 0.55, 0.90, 0.15})
        end
        local titleX = cardX + 0.003
        local titleY = cardTop - lineHeight * 0.55
        context.queueText(
            titleX,
            titleY,
            context.headerSize or context.textSize,
            string.upper(entry.debugName),
            color,
            true
        )
        context.queueRectangle(
            titleX,
            cardTop - lineHeight * 1.50,
            cardWidth - 0.006,
            lineHeight * 0.10,
            {0.34, 0.37, 0.42, 0.90}
        )
        local balanceThreshold = 0.01
        local balanceDirection = math.abs(entry.balance) <= balanceThreshold
            and "balanced"
            or (entry.balance > 0 and "heating" or "cooling")
        local balanceColor = math.abs(entry.balance) <= balanceThreshold
            and {0.70, 0.74, 0.80, 1}
            or (entry.balance > 0 and {1.0, 0.56, 0.18, 1} or {0.42, 0.76, 1.0, 1})
        local summaryLabelX = cardX + 0.003
        local summaryBarX = cardX + cardWidth * 0.25
        local summaryBarWidth = cardWidth * 0.50
        local summaryValueX = cardX + cardWidth * 0.80
        local summaryBarHeight = lineHeight * 0.22
        local function drawBarRow(y, label, value, minimum, maximum, rowColor, valueText)
            local labelText = tostring(label or "?")
            local labelSize = context.textSize
            local labelWidth = summaryBarX - summaryLabelX - 0.002
            local labelTextWidth = getTextWidth(labelSize, labelText)
            if labelTextWidth > labelWidth and labelTextWidth > 0 then
                labelSize = labelSize * labelWidth / labelTextWidth
            end
            context.queueText(summaryLabelX, y, labelSize, labelText, rowColor, true)
            context.queueRectangle(
                summaryBarX,
                y - lineHeight * 0.55,
                summaryBarWidth,
                summaryBarHeight,
                {0.13, 0.14, 0.17, 0.95}
            )
            local barRange = math.max(maximum - minimum, 0.000001)
            local progress = math.clamp((value - minimum) / barRange, 0, 1)
            if progress > 0 then
                context.queueRectangle(
                    summaryBarX,
                    y - lineHeight * 0.55,
                    summaryBarWidth * progress,
                    summaryBarHeight,
                    rowColor
                )
            end
            local valueSize = context.textSize
            local valueWidth = cardX + cardWidth - 0.003 - summaryValueX
            local valueTextWidth = getTextWidth(valueSize, valueText)
            if valueTextWidth > valueWidth and valueTextWidth > 0 then
                valueSize = valueSize * valueWidth / valueTextWidth
            end
            context.queueText(
                summaryValueX,
                y,
                valueSize,
                valueText,
                rowColor,
                false
            )
        end
        context.queueText(summaryLabelX, cardTop - lineHeight * 2.40, context.textSize, "TEMP", color, true)
        context.queueText(
            summaryValueX,
            cardTop - lineHeight * 2.40,
            context.textSize,
            string.format("%.1f C", entry.temperature),
            color,
            false
        )
        local controller = entry.controller or {}
        local controllerValue = math.clamp(tonumber(controller.value) or 0, 0, 1)
        local controllerValueText = controllerValue <= 0.0001
            and "closed"
            or string.format("%.0f%%", controllerValue * 100)
        drawBarRow(
            cardTop - lineHeight * 3.20,
            tostring(controller.label or "THERMOSTAT"),
            controllerValue,
            0,
            1,
            {0.38, 0.88, 0.58, 1},
            controllerValueText
        )
        -- Extra controllers (e.g. the fan clutch) follow the main one; every
        -- card shifts by the same rows so the factor lists stay aligned.
        for controllerIndex, extraController in ipairs(entry.extraControllers or {}) do
            local extraValue = math.clamp(tonumber(extraController.value) or 0, 0, 1)
            drawBarRow(
                cardTop - lineHeight * (3.20 + controllerIndex * 0.80),
                tostring(extraController.label or "?"),
                extraValue,
                0,
                1,
                {0.62, 0.84, 0.96, 1},
                extraController.valueText or string.format("%.0f%%", extraValue * 100)
            )
        end
        local rowShift = (tonumber(view.extraControllerCount) or 0) * 0.80
        drawBarRow(cardTop - lineHeight * (4.00 + rowShift), "HEAT", entry.heat, 0, 1.2, {1.0, 0.58, 0.30, 1}, string.format("%.3f", entry.heat))
        drawBarRow(cardTop - lineHeight * (4.80 + rowShift), "COOL", entry.cooling, 0, 1.2, {0.42, 0.76, 1.0, 1}, string.format("%.3f", entry.cooling))
        context.queueText(summaryLabelX, cardTop - lineHeight * (5.60 + rowShift), context.textSize, "BALANCE", balanceColor, true)
        context.queueText(summaryBarX, cardTop - lineHeight * (5.60 + rowShift), context.textSize, balanceDirection, balanceColor, true)
        context.queueText(
            summaryValueX,
            cardTop - lineHeight * (5.60 + rowShift),
            context.textSize,
            string.format("%+.3f", entry.balance),
            balanceColor,
            false
        )

        local factorTopY = cardTop - lineHeight * (7.00 + rowShift)
        local factorGap = 0.008
        local factorColumnWidth = (cardWidth - 0.006 - factorGap) * 0.5
        local heatColumnX = cardX + 0.003
        local coolingColumnX = heatColumnX + factorColumnWidth + factorGap
        context.queueText(
            heatColumnX,
            factorTopY,
            context.textSize * 0.90,
            "HEATING FACTORS",
            {0.95, 0.72, 0.44, 1},
            true
        )
        context.queueText(
            coolingColumnX,
            factorTopY,
            context.textSize * 0.90,
            "COOLING FACTORS",
            {0.52, 0.82, 1.0, 1},
            true
        )
        local function drawFactor(columnX, y, source, factorColor)
            if source == nil then
                return
            end
            if source.isHeader then
                -- Group header: bold coloured caption without value or bar.
                context.queueText(columnX, y, context.textSize * 0.86, tostring(source.label or ""), source.color or factorColor, true)
                return
            end
            local value = math.max(tonumber(source.value) or 0, 0)
            local minimum = tonumber(source.minimum) or 0
            local maximum = math.max(tonumber(source.maximum) or 1, minimum + 0.000001)
            local valueText = source.valueText
                or string.format("%s%.3f", tostring(source.valuePrefix or ""), value)
            local factorTextSize = context.textSize * 0.92
            local labelWidth = factorColumnWidth * 0.48
            local labelText = tostring(source.label or "?")
            local labelTextWidth = getTextWidth(factorTextSize, labelText)
            if labelTextWidth > labelWidth and labelTextWidth > 0 then
                factorTextSize = factorTextSize * labelWidth / labelTextWidth
            end
            context.queueText(columnX, y, factorTextSize, labelText, factorColor, false)
            context.queueText(
                columnX + factorColumnWidth * 0.52,
                y,
                context.textSize * 0.82,
                valueText,
                factorColor,
                false
            )
            local factorBarX = columnX + factorColumnWidth * 0.75
            local factorBarWidth = factorColumnWidth * 0.23
            local factorBarY = y - lineHeight * 0.48
            context.queueRectangle(
                factorBarX,
                factorBarY,
                factorBarWidth,
                lineHeight * 0.16,
                {0.13, 0.14, 0.17, 0.95}
            )
            context.queueRectangle(
                factorBarX,
                factorBarY,
                factorBarWidth * math.clamp((value - minimum) / (maximum - minimum), 0, 1),
                lineHeight * 0.16,
                factorColor
            )
        end
        local factorY = factorTopY - lineHeight * 0.86
        for factorIndex = 1, view.maximumFactorCount do
            drawFactor(
                heatColumnX,
                factorY,
                entry.heatSources[factorIndex],
                {0.95, 0.58, 0.30, 1}
            )
            drawFactor(
                coolingColumnX,
                factorY,
                entry.coolingSources[factorIndex],
                {0.42, 0.76, 1.0, 1}
            )
            factorY = factorY - lineHeight * 0.86
        end
    end
    local rows = math.ceil(#view.entries / columns)
    view.totalHeight = rows > 0 and rows * (cardHeight + lineHeight * 0.5) or 0

    local detailY = context.topY - view.totalHeight - lineHeight * 0.30
    local detailColor = view.selectedEntry ~= nil and view.selectedEntry.color or {0.46, 0.49, 0.54, 0.82}
    for index, line in ipairs(view.detailLines or {}) do
        local size = context.textSize
        local width = getTextWidth(size, line)
        if width > context.gridWidth and width > 0 then
            size = size * context.gridWidth / width
        end
        context.queueText(
            context.gridX + 0.003,
            detailY - (index - 1) * lineHeight,
            size,
            line,
            index == 1 and detailColor or {0.72, 0.82, 0.94, 0.96},
            false
        )
    end
end

local function buildConsumableSubsectionsState(headVehicleName, consumableView, consumableLayout, supportedImplements, activeLineHeight, consumableContentTopGap, subExpandedGap, isExpanded, isSubSectionExpanded)
    local subsections = {
        {
            subId = "consumables:vehicle",
            defaultExpanded = true,
            isHead = true,
            view = consumableView,
            layout = consumableLayout,
            title = string.format("%s (Vehicle | %d groups)", headVehicleName, #consumableView.sections)
        }
    }
    for _, desc in ipairs(supportedImplements) do
        local implView = buildImplementConsumableDebugView(desc.vehicle, desc.spec, desc.key)
        table.insert(subsections, {
            subId = "consumables:impl:" .. desc.key,
            defaultExpanded = false,
            isHead = false,
            vehicle = desc.vehicle,
            view = implView,
            layout = buildConsumableGridLayout(implView, activeLineHeight, 2),
            title = implView.summary ~= ""
                and string.format("%s (Implement | %s)", desc.name, implView.summary)
                or string.format("%s (Implement | none)", desc.name)
        })
    end
    local hasSection = #consumableView.sections > 0 or #supportedImplements > 0
    local totalHeight = 0
    if hasSection and isExpanded then
        for _, sub in ipairs(subsections) do
            totalHeight = totalHeight + activeLineHeight
            if isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                totalHeight = totalHeight
                    + (#sub.view.sections > 0 and (consumableContentTopGap + sub.layout.totalHeight) or activeLineHeight)
                    + subExpandedGap
            end
        end
    end
    return {
        subsections = subsections,
        hasSection = hasSection,
        totalHeight = totalHeight
    }
end

local function drawConsumableSubsections(ctx, consumableState)
    local currentY = ctx.currentY
    if not consumableState.hasSection then
        return currentY
    end
    ctx.registerButton(
        "consumables",
        ctx.textStartX,
        currentY - ctx.activeLineHeight * 1.1,
        ctx.contentWidth,
        ctx.activeLineHeight * 1.3
    )
    ctx.queueText(
        ctx.textStartX,
        currentY,
        ctx.sectionHeaderSize,
        ctx.getToggleMarker("consumables") .. ctx.consumableView.title,
        {1, 1, 1, 1},
        true
    )
    currentY = currentY - ctx.activeLineHeight
    if ctx.isSectionExpanded("consumables") then
        local consSubX = ctx.textStartX + ctx.subIndent
        local consSubWidth = ctx.contentWidth - ctx.subIndent
        for _, sub in ipairs(consumableState.subsections) do
            currentY = ctx.drawSubHeader(
                sub.subId,
                sub.title,
                sub.defaultExpanded,
                sub.isHead,
                consSubX,
                currentY,
                consSubWidth
            )
            if ctx.isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                if #sub.view.sections > 0 then
                    currentY = currentY - ctx.consumableContentTopGap
                    drawConsumableGrid({
                        self = ctx.self,
                        vehicle = sub.isHead and ctx.vehicle or sub.vehicle,
                        gridX = consSubX,
                        gridWidth = consSubWidth,
                        topY = currentY,
                        textSize = ctx.activeNormalSize,
                        headerSize = ctx.sectionHeaderSize,
                        lineHeight = ctx.activeLineHeight,
                        queueText = ctx.queueText,
                        queueRectangle = ctx.queueRectangle,
                        registerButton = ctx.registerButton
                    }, sub.view, sub.layout)
                    currentY = currentY - sub.layout.totalHeight - ctx.subExpandedGap
                else
                    ctx.queueText(
                        consSubX,
                        currentY,
                        ctx.activeNormalSize,
                        sub.isHead and "No consumables" or "No implement consumables",
                        {0.55, 0.58, 0.63, 1},
                        false
                    )
                    currentY = currentY - ctx.activeLineHeight - ctx.subExpandedGap
                end
            end
        end
        currentY = currentY - ctx.sectionGap
    end
    return currentY
end

local function buildElectricalDebugView(vehicle)
    local entry = ADS_Electrical ~= nil and ADS_Electrical.getDebugDisplayEntry ~= nil
        and ADS_Electrical.getDebugDisplayEntry(vehicle)
        or nil
    local cardLineCount = entry ~= nil and 7 or 0
    local extraLineCount = entry ~= nil and (1 + (entry.externalPower ~= nil and 2 or 0)) or 0
    return {
        entry = entry,
        cardLineCount = cardLineCount,
        extraLineCount = extraLineCount,
        lineCount = cardLineCount + extraLineCount,
        totalHeight = cardLineCount + extraLineCount
    }
end

local function drawElectricalCard(context, view)
    local entry = view.entry
    if entry == nil then
        return
    end

    local lineHeight = context.lineHeight
    local gapX = 0.008
    local cardWidth = (context.gridWidth - gapX) * 0.5
    local cardHeight = lineHeight * view.cardLineCount
    local cardTop = context.topY
    local cardY = cardTop - cardHeight
    local padding = 0.004
    local leftX = context.gridX + padding
    local rightCardX = context.gridX + cardWidth + gapX
    local rightX = rightCardX + padding
    local colors = {
        battery = {0.46, 0.86, 0.58, 1},
        temperature = {1.0, 0.68, 0.30, 1},
        acceptance = {0.70, 0.62, 1.0, 1},
        voltage = {0.48, 0.78, 1.0, 1},
        generation = {0.42, 0.92, 0.74, 1},
        load = {1.0, 0.72, 0.34, 1}
    }
    context.queueRectangle(context.gridX, cardY, cardWidth, cardHeight, {0.06, 0.08, 0.11, 0.24})
    context.queueRectangle(rightCardX, cardY, cardWidth, cardHeight, {0.06, 0.08, 0.11, 0.24})

    local function drawInline(xStart, availableWidth, y, parts, sizeScale)
        local x = xStart
        local size = context.textSize * (sizeScale or 0.82)
        local totalWidth = 0
        local spacingWidth = getTextWidth(size, "  ")
        for index, part in ipairs(parts) do
            totalWidth = totalWidth + getTextWidth(size, tostring(part.text or ""))
            if index < #parts then
                totalWidth = totalWidth + spacingWidth
            end
        end
        if totalWidth > availableWidth and totalWidth > 0 then
            size = size * availableWidth / totalWidth
            spacingWidth = getTextWidth(size, "  ")
        end
        for _, part in ipairs(parts) do
            local text = tostring(part.text or "")
            context.queueText(x, y, size, text, part.color or {0.82, 0.90, 1.0, 1}, part.bold == true)
            x = x + getTextWidth(size, text) + spacingWidth
        end
    end

    local function getMetricValueText(metric)
        return metric ~= nil and tostring(metric.valueText or "-") or "-"
    end

    local function drawMetricChunk(xStart, y, prefix, metrics, firstIndex, lastIndex, color)
        local parts = {{text = prefix, color = {0.82, 0.90, 1.0, 1}, bold = true}}
        for index = firstIndex, math.min(lastIndex, #metrics) do
            local metric = metrics[index]
            table.insert(parts, {text = tostring(metric.label or "?"), color = color, bold = true})
            table.insert(parts, {text = getMetricValueText(metric), color = color})
        end
        drawInline(xStart, cardWidth - padding * 2, y, parts, 0.74)
    end

    local function drawSectionTitle(xStart, y, title)
        context.queueText(
            xStart,
            y,
            context.headerSize or context.textSize,
            string.upper(title),
            {0.82, 0.90, 1.0, 1},
            true
        )
        context.queueRectangle(
            xStart,
            y - lineHeight * 0.92,
            cardWidth - padding * 2,
            lineHeight * 0.08,
            {0.26, 0.30, 0.36, 0.85}
        )
    end

    local function drawSocBar(xStart, y, metric)
        local color = colors[metric.colorType] or {0.82, 0.90, 1.0, 1}
        local label = tostring(metric.label or "SOC")
        local valueText = tostring(metric.valueText or string.format("%.0f%%", metric.value * 100))
        local barX = xStart + cardWidth * 0.23
        local barWidth = cardWidth * 0.56
        context.queueText(xStart, y, context.textSize * 0.82, label, color, true)
        context.queueText(barX + barWidth + padding, y, context.textSize * 0.82, valueText, color, false)
        context.queueRectangle(barX, y - lineHeight * 0.55, barWidth, lineHeight * 0.20, {0.13, 0.14, 0.17, 0.95})
        local range = math.max(metric.maximum - metric.minimum, 0.000001)
        local progress = math.clamp((metric.value - metric.minimum) / range, 0, 1)
        if progress > 0 then
            context.queueRectangle(barX, y - lineHeight * 0.55, barWidth * progress, lineHeight * 0.20, color)
        end
    end

    local y = cardTop - lineHeight * 0.55
    drawSectionTitle(leftX, y, "CURRENT FLOW")
    y = y - lineHeight * 1.10
    local alternator = entry.currentMetrics[1]
    local rawOutput = entry.currentMetrics[2]
    local totalLoad = entry.currentMetrics[3]
    drawInline(leftX, cardWidth - padding * 2, y, {
        {text = "ALTERNATOR", color = colors.generation, bold = true},
        {text = getMetricValueText(alternator), color = colors.generation},
        {text = "RAW OUTPUT", color = colors.generation, bold = true},
        {text = getMetricValueText(rawOutput), color = colors.generation},
        {text = "LOAD", color = colors.load, bold = true},
        {text = getMetricValueText(totalLoad), color = colors.load}
    })
    y = y - lineHeight * 0.86
    local balanceColor = entry.netCurrentA > 0.05 and colors.generation
        or (entry.netCurrentA < -0.05 and {1.0, 0.34, 0.28, 1} or {0.65, 0.69, 0.74, 1})
    drawInline(leftX, cardWidth - padding * 2, y, {
        {text = "BALANCE", color = balanceColor, bold = true},
        {text = string.format("%s  %+.1f A", entry.status, entry.netCurrentA), color = balanceColor}
    })
    y = y - lineHeight * 1.10

    drawSectionTitle(leftX, y, "BATTERY")
    y = y - lineHeight * 1.10
    drawSocBar(leftX, y, entry.batteryMetrics[1])
    y = y - lineHeight * 0.86
    local health = entry.batteryMetrics[2]
    local capacity = entry.batteryMetrics[3]
    local temperature = entry.batteryMetrics[4]
    local acceptance = entry.batteryMetrics[5]
    drawInline(leftX, cardWidth - padding * 2, y, {
        {text = "HEALTH", color = colors.battery, bold = true}, {text = getMetricValueText(health), color = colors.battery},
        {text = "CAP", color = colors.battery, bold = true}, {text = getMetricValueText(capacity), color = colors.battery},
        {text = "TEMP", color = colors.temperature, bold = true}, {text = getMetricValueText(temperature), color = colors.temperature},
        {text = "ACCEPT", color = colors.acceptance, bold = true}, {text = getMetricValueText(acceptance), color = colors.acceptance}
    })

    local rightY = cardTop - lineHeight * 0.55
    drawSectionTitle(rightX, rightY, "VOLTAGE")
    rightY = rightY - lineHeight * 1.10
    local voltageParts = {}
    for _, metric in ipairs(entry.voltageMetrics) do
        table.insert(voltageParts, {text = metric.label, color = colors.voltage, bold = true})
        table.insert(voltageParts, {text = getMetricValueText(metric), color = colors.voltage})
    end
    drawInline(rightX, cardWidth - padding * 2, rightY, voltageParts)
    rightY = rightY - lineHeight * 1.10

    drawSectionTitle(rightX, rightY, "GENERATION / CONSUMERS")
    rightY = rightY - lineHeight * 1.10
    drawMetricChunk(rightX, rightY, "GEN", entry.generationFactors, 1, 3, colors.generation)
    rightY = rightY - lineHeight * 0.78
    drawMetricChunk(rightX, rightY, "GEN", entry.generationFactors, 4, 6, colors.generation)
    rightY = rightY - lineHeight * 0.78
    drawMetricChunk(rightX, rightY, "LOAD", entry.consumers, 1, 3, colors.load)
    rightY = rightY - lineHeight * 0.78
    drawMetricChunk(rightX, rightY, "LOAD", entry.consumers, 4, 6, colors.load)

    local extraY = cardY - lineHeight * 0.72
    context.queueText(leftX, extraY, context.textSize * 0.70, entry.diagnostics, {0.58, 0.64, 0.72, 0.95}, false)
    if entry.externalPower ~= nil then
        local external = entry.externalPower
        local externalY = extraY - lineHeight * 0.86
        context.queueText(leftX, externalY, context.textSize * 0.80, string.format("EXTERNAL POWER  %s  %s", external.role, external.partner), {0.42, 0.92, 0.86, 1}, true)
        externalY = externalY - lineHeight * 0.78
        drawInline(leftX, context.gridWidth - padding * 2, externalY, {
            {text = "BALANCE", color = colors.generation, bold = true},
            {text = string.format("%+.1f A", external.balanceCurrentA), color = colors.generation},
            {text = string.format("COMBINED SOC %.0f%%  NET %+.1f A", external.compositeSoc * 100, external.commonNetA), color = {0.42, 0.92, 0.86, 1}}
        }, 0.76)
    end
end


-- =====================================================================================
--                              DRIVETRAIN
-- =====================================================================================

local DRIVETRAIN_LOAD_BAR_MAX = 1.5

local function buildDrivetrainDebugView(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle:getMotor()
    local function number(value, fallback, minimum, maximum)
        return AdvancedDamageSystem.sanitizeNumber(value, fallback or 0, minimum, maximum)
    end
    local function text(key)
        return g_i18n:getText("ads_debug_dt_" .. key)
    end
    local function power(value)
        return string.format(text("power_format"), value, value * 1.36)
    end
    local rows = {}
    local function metrics(firstLabel, firstValue, secondLabel, secondValue)
        rows[#rows + 1] = {kind = "metrics", entries = {
            {label = firstLabel, value = firstValue},
            {label = secondLabel, value = secondValue}
        }}
    end

    local motorLoad = number(vehicle:getMotorLoadPercentage(), 0, 0)
    local dynamicMotorLoad = number(spec.dynamicMotorLoad, 0, 0)
    rows[#rows + 1] = {kind = "load", label = "motorLoad", value = motorLoad, color = {1.0, 0.66, 0.30, 1}}
    rows[#rows + 1] = {kind = "load", label = "dynamicMotorLoad", value = dynamicMotorLoad, color = {0.38, 0.82, 1.0, 1}}
    local deltaPoints = (dynamicMotorLoad - motorLoad) * 100
    local relativeDelta = motorLoad > 0.0001
        and string.format("%+.1f%%", deltaPoints / motorLoad)
        or "--"
    metrics(text("difference"), string.format(text("difference_format"), deltaPoints, relativeDelta),
        text("average_load"), string.format("%.1f%%", number(spec.avgDynamicMotorLoad, 0, 0) * 100))
    local function compensationFlag(label, amount, sign)
        if vehicle.isServer ~= true then
            return {label = text(label), value = text("server_only")}
        end
        amount = number(amount, 0, 0)
        local active = amount > 0.0001
        return {label = text(label), active = active, value = string.format(text("compensation_format"),
            text(active and "compensation_on" or "compensation_off"), amount * sign * 100)}
    end
    rows[#rows + 1] = {kind = "metrics", entries = {
        compensationFlag("field_compensation", spec.dynamicMotorLoadFieldAddition, 1),
        compensationFlag("released_compensation", spec.dynamicMotorLoadDampingCompensation, -1)
    }}

    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    local isEngineActive = motorState == MotorState.ON or motorState == MotorState.STARTING
    local motorRotSpeed = isEngineActive and number(motor:getMotorRotSpeed(), 0, 0) or 0
    -- The last* sample is before virtual PTO scaling. External torque also
    -- contains ADS drivetrain losses, so show pure PTO demand separately.
    local hasPhysicsSample = vehicle.isServer == true
        and motor.lastMotorAvailableTorque ~= nil and motor.lastMotorExternalTorque ~= nil
    local availableTorque = isEngineActive and number(motor.lastMotorAvailableTorque, 0, 0) or 0
    local externalTorque = isEngineActive and number(motor.lastMotorExternalTorque, 0, 0) or 0
    local externalPower = externalTorque * motorRotSpeed -- kNm * rad/s = kW
    local externalLoad = availableTorque > 0.0001
        and string.format("%.1f%%", externalTorque / availableTorque * 100) or "--"
    local unavailable = vehicle.isServer == true and "--" or text("server_only")
    metrics(text("external_power"), hasPhysicsSample and power(externalPower) or unavailable,
        text("external_torque"), hasPhysicsSample
            and string.format(text("torque_format"), externalTorque, externalLoad) or unavailable)

    local ptoLoadData = ADS_VehicleState.getPtoLoadData(vehicle)
    local ptoDemandPower = ptoLoadData.demandPower
    local ptoRatio = motor.getPtoMotorRpmRatio ~= nil and number(motor:getPtoMotorRpmRatio(), 0, 0) or 0
    metrics(text("pto_demand"), ptoDemandPower ~= nil and power(ptoDemandPower) or "--",
        text("virtual_factor"), string.format("x%.2f", isEngineActive
            and number(motor.externalTorqueVirtualMultiplicator, 1, 0) or 1))
    metrics(text("pto_load"), ptoDemandPower ~= nil and ptoLoadData.ratedPower > 0.001
            and string.format("%.1f%%", ptoLoadData.load * 100) or "--",
        text("pto_reference_power"), power(ptoLoadData.ratedPower))
    metrics(text("drive_power"), hasPhysicsSample
            and power(math.max(availableTorque - externalTorque, 0) * motorRotSpeed) or unavailable,
        text("rated_power"), power(number(motor.peakMotorPower, 0, 0)))
    local physicalLoad = hasPhysicsSample and motor.lastMotorAppliedTorque ~= nil and availableTorque > 0.0001
        and string.format("%.1f%%", number(motor.lastMotorAppliedTorque, 0, 0) / availableTorque * 100) or unavailable
    metrics(text("physical_load"), physicalLoad,
        text("available_power"), hasPhysicsSample and power(availableTorque * motorRotSpeed) or unavailable)

    metrics(text("speed"), string.format(text("speed_format"), number(vehicle:getLastSpeed(), 0, 0),
            number(spec.avgSpeed, 0, 0)),
        text("rpm"), string.format(text("rpm_format"), number(motor:getLastModulatedMotorRpm(), 0, 0),
            number(motor.maxRpm, 0, 0)))
    local requiredPtoMotorRpm = nil
    if not isEngineActive then
        requiredPtoMotorRpm = 0
    elseif ptoRatio > 0.0001 and PowerConsumer ~= nil and PowerConsumer.getMaxPtoRpm ~= nil then
        local ok, rpm = pcall(PowerConsumer.getMaxPtoRpm, vehicle)
        if ok then
            requiredPtoMotorRpm = number(rpm, 0, 0) * ptoRatio
        end
    end
    metrics(text("physical_rpm"), vehicle.isServer == true
            and string.format(text("single_rpm_format"), motorRotSpeed * 30 / math.pi) or unavailable,
        text("pto_motor_rpm"), requiredPtoMotorRpm ~= nil
            and string.format(text("single_rpm_format"), requiredPtoMotorRpm) or "--")
    metrics(text("throttle"), string.format("%.0f%%", number(motor.lastAcceleratorPedal, 0, 0, 1) * 100),
        text("brake"), string.format("%.0f%%", number((spec.chassisBrakeState or {}).pedal, 0, 0, 1) * 100))
    local targetGear = number(motor.targetGear) * number(motor.currentDirection, 1)
    metrics(text("gear"), string.format(text("gear_format"), number(motor.gear), targetGear,
            number(motor.activeGearGroupIndex)),
        text("gear_ratio"), string.format("%.2f", number(motor:getGearRatio())))
    metrics(text("draft"), string.format(text("draft_format"), number(spec.activeDraftMaxForce, 0, 0),
            number(spec.activeDraftEffectiveForceCap, 0, 0)),
        text("fluctuations"), string.format("%.3f", number(spec.avgAbsDiffAcc, 0, 0)))

    local cvt = vehicle.spec_CVTaddon
    if cvt ~= nil and AdvancedDamageSystem.hasCVTAddon(vehicle) then
        local function flag(value)
            return g_i18n:getText(value == 1 and "ads_ws_option_yes" or "ads_ws_option_no")
        end
        metrics(text("cvt_damage"), string.format("%.3f%%", number(cvt.CVTdamage)),
            text("cvt_pressure"), flag(cvt.forDBL_highpressure))
        metrics(text("cvt_warnings"), string.format(text("cvt_status_format"),
                flag(cvt.forDBL_warndamage), flag(cvt.forDBL_warnheat)),
            text("cvt_critical"), string.format(text("cvt_status_format"),
                flag(cvt.forDBL_critdamage), flag(cvt.forDBL_critheat)))
    end
    rows[#rows + 1] = {kind = "note", text = text("external_note")}
    rows[#rows + 1] = {kind = "note", text = text("power_note")}
    return {rows = rows, lineCount = #rows}
end

local function drawDrivetrainSection(context, view)
    local width = context.width
    local textSize = context.textSize
    local lineHeight = context.lineHeight
    local mutedColor = {0.62, 0.66, 0.72, 1}
    local function fittedText(x, y, maxWidth, value, color, bold, size)
        size = size or textSize
        local measuredWidth = getTextWidth(size, value)
        if measuredWidth > maxWidth and measuredWidth > 0 then
            size = size * maxWidth / measuredWidth
        end
        context.queueText(x, y, size, value, color, bold)
    end
    for index, row in ipairs(view.rows) do
        local y = context.topY - (index - 1) * lineHeight
        if row.kind == "load" then
            local barX = context.x + width * 0.25
            local barWidth = width * 0.59
            local barY = y - lineHeight * 0.62
            local barHeight = lineHeight * 0.35
            fittedText(context.x, y, width * 0.24, row.label, row.color, true)
            context.queueRectangle(barX, barY, barWidth, barHeight, {0.13, 0.14, 0.17, 0.95})
            local progress = math.clamp(row.value / DRIVETRAIN_LOAD_BAR_MAX, 0, 1)
            if progress > 0 then
                context.queueRectangle(barX, barY, barWidth * progress, barHeight, row.color)
            end
            -- Both rows share a 0..150% scale; the white tick marks 100%.
            context.queueRectangle(barX + barWidth / DRIVETRAIN_LOAD_BAR_MAX,
                barY - barHeight * 0.35, width * 0.0015, barHeight * 1.7, {0.86, 0.89, 0.94, 0.9})
            fittedText(context.x + width * 0.86, y, width * 0.14,
                string.format("%.1f%%", row.value * 100), row.color, true)
        elseif row.kind == "metrics" then
            for column, entry in ipairs(row.entries) do
                local columnX = context.x + (column - 1) * width * 0.5
                fittedText(columnX, y, width * 0.17, entry.label, mutedColor, false)
                local valueX, valueWidth = columnX + width * 0.18, width * 0.30
                local valueColor = {0.92, 0.95, 1, 1}
                if entry.active ~= nil then
                    valueColor = entry.active and {0.35, 0.95, 0.45, 1} or mutedColor
                    context.queueRectangle(valueX, y - lineHeight * 0.62, width * 0.004,
                        lineHeight * 0.35, valueColor)
                    valueX, valueWidth = valueX + width * 0.009, valueWidth - width * 0.009
                end
                fittedText(valueX, y, valueWidth, entry.value, valueColor, false)
            end
        else
            fittedText(context.x, y, width, row.text, mutedColor, false, textSize * 0.85)
        end
    end
end

-- =====================================================================================
--                              HYDRAULICS
-- =====================================================================================

-- Presentation only: every value comes from ADS_Hydraulic's server state.
-- Layout: base data (what the simulation defaults to), operation metrics, then three bars with their own
-- colours: pump output, consumer demand (same l/min scale, so they compare directly) and pressure.
local HYDRAULIC_COLORS = {
    baseHeader = {0.62, 0.78, 1.0, 1},
    liveHeader = {0.78, 0.66, 1.0, 1},
    consumerHeader = {1.0, 0.80, 0.40, 1},
    supply = {0.25, 0.85, 0.80, 1},
    demand = {1.0, 0.76, 0.28, 1},
    demandOverload = {1.0, 0.45, 0.32, 1},
    pressure = {0.40, 0.62, 1.0, 1},
    pressureRelief = {1.0, 0.30, 0.50, 1},
    value = {0.92, 0.95, 1, 1},
    estimate = {1.0, 0.82, 0.45, 1}
}
-- Short tag per data source: where the number came from (estimate = formula default, not real data).
local HYDRAULIC_SOURCE_TAGS = {
    estimate = {text = "EST", color = {1.0, 0.82, 0.45, 1}},
    catalog = {text = "CAT", color = {0.45, 0.90, 0.55, 1}},
    xml = {text = "XML", color = {0.50, 0.85, 1.0, 1}},
    console = {text = "CON", color = {1.0, 0.55, 0.85, 1}}
}

local function buildHydraulicsDebugView(vehicle)
    local rows = {}
    local function text(key)
        return (g_i18n:getText("ads_debug_hy_" .. key))
    end
    local function header(title, color)
        rows[#rows + 1] = {kind = "header", text = title, color = color}
    end
    local function metrics(firstLabel, firstValue, secondLabel, secondValue, firstActive)
        local entries = {{label = firstLabel, value = firstValue, active = firstActive}}
        if secondLabel ~= nil then entries[2] = {label = secondLabel, value = secondValue} end
        rows[#rows + 1] = {kind = "metrics", entries = entries}
    end
    local function note(value, color)
        rows[#rows + 1] = {kind = "note", text = value, color = color}
    end
    if vehicle.isServer ~= true then
        note(g_i18n:getText("ads_debug_dt_server_only"))
        return {rows = rows, lineCount = #rows}
    end
    local state = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    if state == nil then
        note(text("unavailable"))
        return {rows = rows, lineCount = #rows}
    end

    local pump = state.pump
    local sources = pump.sources
    -- Value and its source tag in one entry of a two-column data row.
    local function data(label, value, source)
        return {label = label, value = value, source = source}
    end
    local function dataRow(first, second)
        rows[#rows + 1] = {kind = "data", entries = {first, second}}
    end
    -- Entries two per row; an odd last one gets a row alone.
    local function pairedRows(entries, addRow)
        for index = 1, #entries, 2 do addRow(entries[index], entries[index + 1]) end
    end
    local function yesNo(isFirst, firstKey, secondKey)
        return text(isFirst and firstKey or secondKey)
    end
    -- Only what this machine has: a hitch side the simulation can lift with (or
    -- lifts with now), its own boom.
    local ownHitches = ADS_Hydraulic.getOwnHitches(vehicle)
    local hitches = {front = ownHitches.front, rear = ownHitches.rear}
    for _, consumer in ipairs(state.consumers) do
        if consumer.carrier ~= nil then hitches[consumer.carrier] = true end
    end
    local hasOwnBoom = ADS_Hydraulic.hasOwnBoom(vehicle)

    header(text("sec_base"), HYDRAULIC_COLORS.baseHeader)
    dataRow(data(text("pump"), text("type_" .. pump.type), sources.type),
        data(text("flow"), string.format(text("fmt_flow"), pump.maxFlow), sources.maxFlow))
    dataRow(data(text("relief_setting"), string.format(text("fmt_bar"), pump.relief), sources.relief),
        data(text("rated_rpm"), string.format(text("fmt_rpm"), pump.ratedRpm), sources.ratedRpm))
    local steering = state.steering or {}
    local steeringData = steering.isDriveSteering
        and data(text("steering"), "--")
        or pump.powerSteering == false
        and data(text("steering"), text("steering_none"), sources.powerSteering)
        or data(text("steering"), yesNo(pump.separateSteeringPump == true, "steering_separate", "steering_main"),
            sources.separateSteeringPump)
    dataRow(steeringData,
        data(text("circuit"), yesNo(pump.sharedTransmissionCircuit == true, "circuit_shared", "circuit_separate"),
            sources.sharedTransmissionCircuit))
    local capacities = {}
    if hitches.rear then
        capacities[#capacities + 1] = data(text("lift_rear"), string.format(text("fmt_kg"), pump.rearLift),
            sources.rearLift)
    end
    if hitches.front then
        capacities[#capacities + 1] = data(text("lift_front"), string.format(text("fmt_kg"), pump.frontLift),
            sources.frontLift)
    end
    if hasOwnBoom then
        capacities[#capacities + 1] = data(text("lift_boom"), string.format(text("fmt_kg"), pump.boomLift),
            sources.boomLift)
        capacities[#capacities + 1] = data(text("boom_flow"), string.format(text("fmt_flow"), pump.boomFlow),
            sources.boomFlow)
    end
    pairedRows(capacities, dataRow)

    header(text("sec_live"), HYDRAULIC_COLORS.liveHeader)
    metrics(text("oil"), string.format(text("oil_format"), state.oilTemperature, state.viscosityRatio),
        text("efficiency"), string.format(text("efficiency_format"), state.volumetricEfficiency * 100, state.pumpWear * 100))
    -- Shared oil condition, and the pump fill with only the suction losses that take from it.
    local fill = string.format(text("fill_format"), (state.suctionFill or 1) * 100)
    local losses = {}
    for _, loss in ipairs({{"fill_cold", state.coldFill}, {"fill_air", state.airFill},
        {"fill_filter", state.filterFill}}) do
        if (loss[2] or 1) < 0.995 then losses[#losses + 1] = string.format(text(loss[1]), loss[2]) end
    end
    if #losses > 0 then fill = fill .. " (" .. table.concat(losses, " | ") .. ")" end
    metrics(text("oil_state"), string.format(text("oil_state_format"), (state.oilLevel or 1) * 100,
            (state.oilQuality or 1) * 100, (state.filterClogging or 0) * 100),
        text("fill"), fill)
    metrics(text("heat"), string.format(text("heat_format"), (state.totalHeat or 0) * 100),
        text("relief"), state.isReliefOpen
            and string.format(text("relief_open"), state.reliefSeconds, state.reliefFlow) or text("relief_closed"))
    -- Weight the machine's own hitches carry now, against their lifting capacity.
    local hitchLoad = {}
    for _, consumer in ipairs(state.consumers) do
        if consumer.functionId == "lift" and consumer.carrier ~= nil then
            local entry = hitchLoad[consumer.carrier] or {loadKg = 0, capacityKg = consumer.capacityKg}
            entry.loadKg = entry.loadKg + consumer.loadKg
            hitchLoad[consumer.carrier] = entry
        end
    end
    local function loadText(entry)
        if entry == nil then return "--" end
        return string.format(text("load_format"), entry.loadKg, entry.capacityKg,
            entry.capacityKg > 0 and entry.loadKg / entry.capacityKg * 100 or 0)
    end
    local loads = {}
    if hitches.rear then loads[#loads + 1] = {text("load_rear"), loadText(hitchLoad.rear)} end
    if hitches.front then loads[#loads + 1] = {text("load_front"), loadText(hitchLoad.front)} end
    pairedRows(loads, function(first, second)
        metrics(first[1], first[2], second ~= nil and second[1] or nil, second ~= nil and second[2] or nil)
    end)
    -- Boom or loader arm: what it holds (tools, bucket and its contents) against its
    -- capacity. The moving arm is shown first; an idle arm appears while it is known.
    local boom
    for _, consumer in ipairs(state.consumers) do
        if consumer.functionId == "cylinders" and consumer.loadKg ~= nil then
            local better = boom == nil or (consumer.isActive and not boom.isActive)
                or (consumer.isActive == boom.isActive and consumer.loadKg > boom.loadKg)
            if better then boom = consumer end
        end
    end
    -- A machine without its own boom shows the row only while it carries a loader arm.
    if boom ~= nil or hasOwnBoom then
        metrics(text("load_boom"), boom ~= nil and string.format(text("load_boom_format"), tostring(boom.name),
            boom.loadKg, boom.capacityKg or 0, (boom.capacityKg or 0) > 0 and boom.loadKg / boom.capacityKg * 100 or 0)
            or "--")
    end
    -- Steering: flow at fast steering and the pressure the wheels need now; then the
    -- steered axle load behind that pressure and how fast the wheels may follow.
    local fullRate = math.max(ADS_Config.HYDRAULICS.SIMULATION.STEERING.FULL_RATE, 0.001)
    local steerSpeed = text("steer_free")
    if steering.mode == "limited" or steering.mode == "stalled" or steering.mode == "manual"
        or steering.mode == "mechanical" then
        steerSpeed = string.format(text("steer_" .. steering.mode), (steering.maxRate or 0) / fullRate * 100)
    end
    -- Without power steering the driver's effort replaces flow and pressure.
    local steerValue = steering.isDriveSteering and "--" or steering.isMechanical
        and string.format(text("steer_none_format"), (steering.effort or 0) * 100)
        or string.format(text("steer_format"), steering.fullFlow or 0, steering.pressure or 0, steering.relief or 0)
    metrics(text("steer"), steerValue, text("steer_speed"), steerSpeed)
    -- Developer view: which axle steers (wheel data) next to its load.
    if not steering.isDriveSteering then
        metrics(text("steer_axle"), loadText({loadKg = steering.axleKg or 0, capacityKg = steering.ratedKg or 0})
            .. " | " .. tostring(steering.axlePosition or "front"))
    end

    -- Pump output and demand share one l/min scale (0..max(nominal flow, demand)): the demand bar's tick shows
    -- the flow available right now, the output bar's tick the nominal flow.
    local flowScale = math.max(pump.maxFlow, state.demandFlow, 1)
    rows[#rows + 1] = {kind = "bar", label = text("supply_bar"), progress = state.availableFlow / flowScale,
        value = string.format(text("supply_bar_format"), state.availableFlow, pump.maxFlow),
        color = HYDRAULIC_COLORS.supply, tick = pump.maxFlow / flowScale}
    rows[#rows + 1] = {kind = "bar", label = text("demand_bar"), progress = state.demandFlow / flowScale,
        value = string.format(text("demand_format"), state.demandFlow, state.availableFlow),
        color = state.demandFlow > state.availableFlow and HYDRAULIC_COLORS.demandOverload or HYDRAULIC_COLORS.demand,
        tick = state.availableFlow / flowScale}
    rows[#rows + 1] = {kind = "bar", label = text("pressure"), progress = state.pressure / math.max(state.relief, 1),
        value = string.format(text("pressure_format"), state.pressure, state.relief),
        color = state.isReliefOpen and HYDRAULIC_COLORS.pressureRelief or HYDRAULIC_COLORS.pressure, tick = 1}

    header(text("sec_consumers"), HYDRAULIC_COLORS.consumerHeader)
    if not state.isRunning then
        note(text("engine_off"))
    elseif #state.consumers == 0 then
        note(text("no_consumers"))
    end
    for _, consumer in ipairs(state.consumers) do
        local line = string.format(text("consumer_format"), tostring(consumer.name),
            text("fn_" .. consumer.functionId), text("dir_" .. consumer.direction),
            consumer.delivered, consumer.potentialDemand or consumer.demand, consumer.required)
        if consumer.isStalled then line = text("stalled") .. " " .. line end
        rows[#rows + 1] = {kind = "consumer", text = line, source = consumer.flowSource,
            color = consumer.isStalled and {1.0, 0.45, 0.40, 1} or HYDRAULIC_COLORS.value}
    end
    note(text("note"))
    return {rows = rows, lineCount = #rows}
end

local function drawHydraulicsSection(context, view)
    local width = context.width
    local textSize = context.textSize
    local lineHeight = context.lineHeight
    local mutedColor = {0.62, 0.66, 0.72, 1}
    local trackColor = {0.13, 0.14, 0.17, 0.95}
    local tickColor = {0.86, 0.89, 0.94, 0.9}
    local function fittedText(x, y, maxWidth, value, color, bold, size)
        size = size or textSize
        local measuredWidth = getTextWidth(size, value)
        if measuredWidth > maxWidth and measuredWidth > 0 then
            size = size * maxWidth / measuredWidth
        end
        context.queueText(x, y, size, value, color, bold)
    end
    for index, row in ipairs(view.rows) do
        local y = context.topY - (index - 1) * lineHeight
        if row.kind == "header" then
            -- Accent stripe, bold title and a thin rule under it.
            local color = row.color or mutedColor
            context.queueRectangle(context.x, y - lineHeight * 0.85, width * 0.006, lineHeight * 0.7, color)
            fittedText(context.x + width * 0.014, y, width * 0.6, row.text, color, true)
            context.queueRectangle(context.x, y - lineHeight * 0.95, width,
                math.max(lineHeight * 0.04, 0.0004), {color[1], color[2], color[3], 0.35})
        elseif row.kind == "bar" then
            -- Taller bar with a coloured label so the three bars read apart at a glance.
            local barX = context.x + width * 0.18
            local barWidth = width * 0.56
            local barHeight = lineHeight * 0.5
            local barY = y - lineHeight * 0.72
            fittedText(context.x, y, width * 0.17, row.label, row.color, true)
            context.queueRectangle(barX, barY, barWidth, barHeight, trackColor)
            local progress = math.clamp(row.progress or 0, 0, 1)
            if progress > 0 then
                context.queueRectangle(barX, barY, barWidth * progress, barHeight, row.color)
            end
            context.queueRectangle(barX + barWidth * math.clamp(row.tick or 1, 0, 1) - width * 0.0015,
                barY - barHeight * 0.25, width * 0.0015, barHeight * 1.5, tickColor)
            fittedText(context.x + width * 0.76, y, width * 0.24, row.value, row.color, true)
        elseif row.kind == "data" then
            for column, entry in ipairs(row.entries) do
                local columnX = context.x + (column - 1) * width * 0.5
                fittedText(columnX, y, width * 0.16, entry.label, mutedColor, false)
                local tag = HYDRAULIC_SOURCE_TAGS[entry.source]
                local valueColor = entry.source == "estimate" and HYDRAULIC_COLORS.estimate or HYDRAULIC_COLORS.value
                fittedText(columnX + width * 0.17, y, width * 0.24, entry.value, valueColor, true)
                if tag ~= nil then
                    fittedText(columnX + width * 0.42, y, width * 0.07, tag.text, tag.color, false, textSize * 0.8)
                end
            end
        elseif row.kind == "metrics" then
            -- A single entry takes the whole row.
            local valueWidth = #row.entries == 1 and width * 0.83 or width * 0.33
            for column, entry in ipairs(row.entries) do
                local columnX = context.x + (column - 1) * width * 0.5
                fittedText(columnX, y, width * 0.15, entry.label, mutedColor, false)
                local valueColor = entry.active == true and {1.0, 0.45, 0.40, 1} or HYDRAULIC_COLORS.value
                fittedText(columnX + width * 0.16, y, valueWidth, entry.value, valueColor, false)
            end
        elseif row.kind == "consumer" then
            -- Flow source tag (EST/CAT/XML/CON) at the right, as in the base data.
            local tag = HYDRAULIC_SOURCE_TAGS[row.source]
            fittedText(context.x, y, tag ~= nil and width * 0.92 or width, row.text, row.color, false, textSize * 0.95)
            if tag ~= nil then
                fittedText(context.x + width * 0.93, y, width * 0.07, tag.text, tag.color, false, textSize * 0.8)
            end
        else
            fittedText(context.x, y, width, row.text, row.color or mutedColor, false, textSize * 0.85)
        end
    end
end

-- =====================================================================================
--                              CLOGGING SOURCES
-- =====================================================================================

-- Presentation only: ADS_Consumables owns radiator / intake / air-filter clogging and
-- ADS_VehicleState owns the dust / debris / mud source indices (server cache).
-- Top block: 3 component clogging bars (0..100%, 50% effects tick, double bar for air-filter
-- permanent clogging) with level %, +%/h rate, internal multiplier calculation, and D/B/M weights.
-- Bottom block: 3 source bars (0..3, tick at 1.0) with formula and grouped context on the right.
local CLOGGING_SOURCE_BAR_MAX = 3
local CLOGGING_SOURCE_COLORS = {
    header = {0.95, 0.80, 0.45, 1},
    componentsHeader = {0.58, 0.82, 0.98, 1},
    radiator = {0.42, 0.78, 0.96, 1},
    intake = {0.56, 0.86, 0.56, 1},
    filter = {0.95, 0.72, 0.32, 1},
    filterPermanent = {0.92, 0.36, 0.28, 1},
    dust = {0.92, 0.74, 0.42, 1},
    debris = {0.70, 0.88, 0.36, 1},
    mud = {0.78, 0.56, 0.40, 1},
    value = {0.92, 0.95, 1, 1},
    inactive = {0.46, 0.49, 0.54, 1}
}
local CLOGGING_SURFACE_LABELS = {
    none = "no contact",
    paved = "paved",
    hardTerrain = "gravel/dirt",
    softTerrain = "soft ground",
    grass = "grass",
    fieldCrop = "field: crop/stubble",
    fieldSoil = "field: tilled soil",
    heap = "heap",
    snow = "snow"
}

local function formatCloggingFactor(value)
    return string.format("%.2f", tonumber(value) or 0)
end

local function formatCloggingWeights(weights, externalSource, suffix)
    local dustW = tonumber(weights ~= nil and weights.DUST) or 0
    local debrisW = tonumber(weights ~= nil and weights.DEBRIS) or 0
    local mudW = tonumber(weights ~= nil and weights.MUD) or 0
    return string.format("D %.2f / B %.2f / M %.2f -> src %.2f%s",
        dustW, debrisW, mudW, tonumber(externalSource) or 0, suffix or "")
end

local function buildCloggingSourcesView(vehicle, spec)
    local view = {rows = {}, lineCount = 0}
    local function addRow(row)
        table.insert(view.rows, row)
    end

    local C = ADS_Config ~= nil and ADS_Config.CONSUMABLES or {}
    local CC = C.CLOGGING_COMPONENTS or {}
    local effectTick = math.clamp(tonumber(CC.EFFECT_THRESHOLD) or 0.5, 0, 1)
    local loadBase = tonumber(CC.ENGINE_AIRFLOW_LOAD_BASE) or 0.4
    local engineShare = tonumber(CC.AIR_INTAKE_ENGINE_SHARE) or 0.8
    local ramShare = tonumber(CC.AIR_INTAKE_RAM_SHARE) or 0.2
    local debugData = spec.debugData or {}
    local radDbg = debugData.radiator or {}
    local intakeDbg = debugData.airIntake or {}
    local filterDbg = debugData.airFilter or {}
    local capabilities = spec.adsVehicleCapabilities or {}
    local hasBlowOut = capabilities.requiresBlowOut == true
    local hasAirFilter = ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "airFilter")
        and spec.consumables ~= nil and spec.consumables.airFilter ~= nil

    addRow({kind = "header", text = "CLOGGING COMPONENTS  (tick = 50% effects threshold)",
        color = CLOGGING_SOURCE_COLORS.componentsHeader, height = 1.25})

    -- 1. Radiator
    local isServer = vehicle.isServer == true
    local radClog = math.clamp(tonumber(spec.radiatorClogging) or 0, 0, 1)
    local radRatePerHour = (tonumber(radDbg.ratePerHour) or 0) * 100
    local radInternal = tonumber(radDbg.internalMultiplier) or 0
    local radWeights = formatCloggingWeights(CC.RADIATOR, radDbg.externalSource,
        string.format(" | spd x%.2f", tonumber(radDbg.cloggingSpeed or C.CLOGGING_SPEED) or 1))
    addRow({
        kind = "componentBar",
        label = "RADIATOR",
        progress = hasBlowOut and radClog or 0,
        tick = effectTick,
        color = hasBlowOut and CLOGGING_SOURCE_COLORS.radiator or CLOGGING_SOURCE_COLORS.inactive,
        value = hasBlowOut and string.format("%.1f%%", radClog * 100) or "N/A",
        rate = not hasBlowOut and "-" or (isServer and string.format("+%.1f%%/h", radRatePerHour) or "server only"),
        internalText = not hasBlowOut and "not applicable" or (isServer
            and string.format("int %.2f = hypot(fan %.2f, ram %.2f)",
                radInternal, tonumber(radDbg.fanSpeed) or 0, tonumber(radDbg.ramAir) or 0)
            or "telemetry: server only (host)"),
        weightsText = (hasBlowOut and isServer) and radWeights or ""
    })

    -- 2. Air Intake
    local intakeClog = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0, 1)
    local intakeRatePerHour = (tonumber(intakeDbg.ratePerHour) or 0) * 100
    local intakeInternal = tonumber(intakeDbg.internalMultiplier) or 0
    local intakeWeights = formatCloggingWeights(CC.AIR_INTAKE, intakeDbg.externalSource,
        string.format(" | spd x%.2f", tonumber(intakeDbg.cloggingSpeed or C.CLOGGING_SPEED) or 1))
    addRow({
        kind = "componentBar",
        label = "INTAKE",
        progress = hasBlowOut and intakeClog or 0,
        tick = effectTick,
        color = hasBlowOut and CLOGGING_SOURCE_COLORS.intake or CLOGGING_SOURCE_COLORS.inactive,
        value = hasBlowOut and string.format("%.1f%%", intakeClog * 100) or "N/A",
        rate = not hasBlowOut and "-" or (isServer and string.format("+%.1f%%/h", intakeRatePerHour) or "server only"),
        internalText = not hasBlowOut and "not applicable" or (isServer
            and string.format("int %.2f = %.1f*eng %.2f + %.1f*ram %.2f",
                intakeInternal, engineShare, tonumber(intakeDbg.engineAirflow) or 0,
                ramShare, tonumber(intakeDbg.ramAir) or 0)
            or "telemetry: server only (host)"),
        weightsText = (hasBlowOut and isServer) and intakeWeights or ""
    })

    -- 3. Air Filter (double bar: current removable + permanent floor)
    local airFilter = hasAirFilter and spec.consumables.airFilter or nil
    local filterInstalled = airFilter ~= nil and airFilter.installed ~= false
    local filterClog = airFilter ~= nil and math.clamp(tonumber(airFilter.clogging) or 0, 0, 1) or 0
    local filterPerm = airFilter ~= nil and math.clamp(tonumber(airFilter.permanentClogging) or 0, 0, 1) or 0
    local filterRatePerHour = (tonumber(filterDbg.ratePerHour) or 0) * 100
    local filterPermRatePerHour = (tonumber(filterDbg.permanentRatePerHour) or 0) * 100
    local filterInternal = tonumber(filterDbg.internalMultiplier) or 0
    local tierLabel = tostring(filterDbg.airFilterTier or (airFilter ~= nil and airFilter.tier) or "ORIG")
    if tierLabel == "ORIGINAL" then
        tierLabel = "ORIG"
    elseif tierLabel == "PREMIUM" then
        tierLabel = "PREM"
    elseif tierLabel == "LIZARD" then
        tierLabel = "LIZ"
    end
    local filterWeights = formatCloggingWeights(CC.AIR_FILTER, filterDbg.externalSource,
        string.format(" | %s x%.2f", tierLabel, tonumber(filterDbg.tierCloggingMultiplier) or 1))
    local filterValueText
    if not hasAirFilter then
        filterValueText = "N/A"
    elseif not filterInstalled then
        filterValueText = "NO FILTER"
    else
        filterValueText = string.format("%.1f%% (P %.1f%%)", filterClog * 100, filterPerm * 100)
    end
    local filterActive = hasAirFilter and filterInstalled
    addRow({
        kind = "componentBar",
        label = "FILTER",
        progress = filterActive and filterClog or 0,
        secondaryProgress = filterActive and filterPerm or 0,
        secondaryColor = CLOGGING_SOURCE_COLORS.filterPermanent,
        tick = effectTick,
        color = filterActive and CLOGGING_SOURCE_COLORS.filter or CLOGGING_SOURCE_COLORS.inactive,
        value = filterValueText,
        rate = not filterActive and "-" or (isServer
            and string.format("+%.1f%%/h (P +%.1f)", filterRatePerHour, filterPermRatePerHour)
            or "server only"),
        internalText = not hasAirFilter and "not applicable"
            or (not filterInstalled and "filter removed"
            or (isServer
                and string.format("int %.2f = rpm %.2f*(%.1f+%.1f*load %.2f)",
                    filterInternal, tonumber(filterDbg.rpmRatio) or 0, loadBase, 1 - loadBase,
                    tonumber(filterDbg.motorLoad) or 0)
                or string.format("telemetry: server only (host) | %s", tierLabel))),
        weightsText = (filterActive and isServer) and filterWeights or ""
    })

    addRow({kind = "spacer", height = 0.5})
    addRow({kind = "header", text = "SOURCES AROUND THE MACHINE",
        color = CLOGGING_SOURCE_COLORS.header, height = 1.25})

    local function finalizeLineCount()
        local total = 0
        for _, row in ipairs(view.rows) do
            total = total + (row.height or 1.0)
        end
        view.lineCount = total
        return view
    end

    local state = spec.cloggingSources
    if not vehicle.isServer or state == nil then
        addRow({kind = "text", text = vehicle.isServer and "sources: waiting for the first 500 ms snapshot"
            or "sources: server only (host)"})
        return finalizeLineCount()
    end

    local surface, work, weather = state.surface, state.work, state.weather
    local surfaceLabel = CLOGGING_SURFACE_LABELS[surface.id] or tostring(surface.id)
    local speedText = string.format("speed %s (%.1f km/h)", formatCloggingFactor(state.speedFactor), state.speed)
    local cropText = work.debrisKind == "harvest" and string.format(" %s/%s", tostring(work.crop or "?"),
        tostring(work.cropClass or "?")) or ""

    -- Grouped context shown on the right of the three bar rows.
    local weatherDetail = string.format(
        "wet %.0f%% (x%s) | rain %.2f (x%s) | no rain %s (x%s) | %s (x%s)",
        weather.wetness * 100, formatCloggingFactor(weather.wetnessFactor),
        weather.rain, formatCloggingFactor(weather.rainFactor),
        weather.hoursSinceRain ~= nil and string.format("%.1fh", weather.hoursSinceRain) or "-",
        formatCloggingFactor(weather.droughtFactor),
        weather.temperature ~= nil and string.format("%.1fC", weather.temperature) or "temp -",
        formatCloggingFactor(weather.heatFactor))

    local workParts = {}
    for _, entry in ipairs(work.entries or {}) do
        table.insert(workParts, string.format("%s [%s%s: dust %s, debris %s]", tostring(entry.name),
            tostring(entry.kind), entry.crop ~= nil and (" " .. tostring(entry.crop)) or "",
            formatCloggingFactor(entry.dust), formatCloggingFactor(entry.debris)))
    end
    local workDetail = #workParts > 0 and table.concat(workParts, " | ") or "none (off/raised or slow)"

    local countParts = {}
    for surfaceId, count in pairs(surface.counts or {}) do
        table.insert(countParts, string.format("%s %d", CLOGGING_SURFACE_LABELS[surfaceId] or surfaceId, count))
    end
    table.sort(countParts)
    local surfaceDetail = string.format("wheels %d/%d: %s",
        surface.groundedWheels, surface.wheelCount, #countParts > 0 and table.concat(countParts, ", ") or "-")

    -- Three rows: bar, value, calculation, and related context on the right.
    local function addBar(label, value, target, color, formula, detailLabel, detailText)
        local arrow = math.abs(target - value) > 0.005 and string.format(" -> %.2f", target) or ""
        addRow({kind = "bar", label = label, progress = value / CLOGGING_SOURCE_BAR_MAX,
            tick = 1 / CLOGGING_SOURCE_BAR_MAX, value = string.format("%.2f%s", value, arrow),
            color = value > 0.005 and color or CLOGGING_SOURCE_COLORS.inactive,
            formula = formula, formulaColor = color,
            detailLabel = detailLabel, detailText = detailText})
    end
    addBar("DUST", state.dust, state.targetDust, CLOGGING_SOURCE_COLORS.dust, string.format(
        "= (surface %s [%s] x %s + work %s [%s]) x dry %s",
        formatCloggingFactor(surface.dust), surfaceLabel, speedText,
        formatCloggingFactor(work.dust), tostring(work.dustKind or "none"),
        formatCloggingFactor(weather.dryness)), "weather", weatherDetail)
    addBar("DEBRIS", state.debris, state.targetDebris, CLOGGING_SOURCE_COLORS.debris, string.format(
        "= work %s [%s%s] x wet %s",
        formatCloggingFactor(work.debris), tostring(work.debrisKind or "none"), cropText,
        formatCloggingFactor(weather.debrisWetFactor)), "work", workDetail)
    addBar("MUD", state.mud, state.targetMud, CLOGGING_SOURCE_COLORS.mud, string.format(
        "= surface %s [%s] x %s x wet %s",
        formatCloggingFactor(surface.mud), surfaceLabel, speedText, formatCloggingFactor(weather.mudWetFactor)),
        "surface", surfaceDetail)

    return finalizeLineCount()
end

local function drawCloggingSourcesSection(context, view)
    local width = context.width
    local textSize = context.textSize
    local lineHeight = context.lineHeight
    local mutedColor = {0.62, 0.66, 0.72, 1}
    local trackColor = {0.13, 0.14, 0.17, 0.95}
    local tickColor = {0.86, 0.89, 0.94, 0.9}
    local dividerColor = {mutedColor[1], mutedColor[2], mutedColor[3], 0.3}
    local function fittedText(x, y, maxWidth, value, color, bold, size)
        size = size or textSize
        local measuredWidth = getTextWidth(size, value)
        if measuredWidth > maxWidth and measuredWidth > 0 then
            size = size * maxWidth / measuredWidth
        end
        context.queueText(x, y, size, value, color, bold)
    end
    local y = context.topY
    for _, row in ipairs(view.rows) do
        if row.kind == "spacer" then
            -- Vertical gap between subsections.
        elseif row.kind == "header" then
            local color = row.color or mutedColor
            context.queueRectangle(context.x, y - lineHeight * 0.85, width * 0.006, lineHeight * 0.7, color)
            fittedText(context.x + width * 0.014, y, width * 0.8, row.text, color, true)
            context.queueRectangle(context.x, y - lineHeight * 0.95, width,
                math.max(lineHeight * 0.04, 0.0004), {color[1], color[2], color[3], 0.35})
        elseif row.kind == "componentBar" then
            -- Label | bar (50% tick, double bar for filter permanent) | % | +%/h | internal calc | weights.
            local barX = context.x + width * 0.072
            local barWidth = width * 0.110
            local barHeight = lineHeight * 0.5
            local barY = y - lineHeight * 0.72
            fittedText(context.x, y, width * 0.068, row.label, row.color, true)
            context.queueRectangle(barX, barY, barWidth, barHeight, trackColor)
            local progress = math.clamp(row.progress or 0, 0, 1)
            if progress > 0 then
                context.queueRectangle(barX, barY, barWidth * progress, barHeight, row.color)
            end
            local secondary = math.clamp(row.secondaryProgress or 0, 0, 1)
            if secondary > 0 and row.secondaryColor ~= nil then
                context.queueRectangle(barX, barY, barWidth * secondary, barHeight, row.secondaryColor)
                context.queueRectangle(barX + barWidth * secondary - width * 0.001, barY,
                    width * 0.001, barHeight, {1, 0.92, 0.88, 0.9})
            end
            -- Tick at 50% (negative effects threshold).
            context.queueRectangle(barX + barWidth * math.clamp(row.tick or 0.5, 0, 1) - width * 0.0015,
                barY - barHeight * 0.25, width * 0.0015, barHeight * 1.5, tickColor)
            fittedText(context.x + width * 0.190, y, width * 0.105, row.value or "", row.color, true)
            fittedText(context.x + width * 0.300, y, width * 0.115, row.rate or "",
                CLOGGING_SOURCE_COLORS.value, false, textSize * 0.95)
            context.queueRectangle(context.x + width * 0.422, y - lineHeight * 0.82,
                math.max(width * 0.001, 0.0005), lineHeight * 0.68, dividerColor)
            fittedText(context.x + width * 0.428, y, width * 0.294, row.internalText or "",
                CLOGGING_SOURCE_COLORS.value, false, textSize * 0.95)
            if row.weightsText ~= nil and row.weightsText ~= "" then
                context.queueRectangle(context.x + width * 0.728, y - lineHeight * 0.82,
                    math.max(width * 0.001, 0.0005), lineHeight * 0.68, dividerColor)
                fittedText(context.x + width * 0.734, y, width * 0.266, row.weightsText,
                    mutedColor, false, textSize * 0.95)
            end
        elseif row.kind == "bar" then
            -- Label | short bar | value | calculation | grouped context, all on one line.
            local barX = context.x + width * 0.06
            local barWidth = width * 0.10
            local barHeight = lineHeight * 0.5
            local barY = y - lineHeight * 0.72
            fittedText(context.x, y, width * 0.055, row.label, row.color, true)
            context.queueRectangle(barX, barY, barWidth, barHeight, trackColor)
            local progress = math.clamp(row.progress or 0, 0, 1)
            if progress > 0 then
                context.queueRectangle(barX, barY, barWidth * progress, barHeight, row.color)
            end
            -- The tick marks index 1.0, ordinary field work.
            context.queueRectangle(barX + barWidth * math.clamp(row.tick or 0, 0, 1) - width * 0.0015,
                barY - barHeight * 0.25, width * 0.0015, barHeight * 1.5, tickColor)
            fittedText(context.x + width * 0.168, y, width * 0.082, row.value, row.color, true)
            if row.formula ~= nil then
                local formulaMaxWidth = row.detailText ~= nil and width * 0.36 or width * 0.74
                fittedText(context.x + width * 0.256, y, formulaMaxWidth, row.formula,
                    row.formulaColor or row.color, false, textSize * 0.95)
            end
            if row.detailText ~= nil then
                context.queueRectangle(context.x + width * 0.622, y - lineHeight * 0.82,
                    math.max(width * 0.001, 0.0005), lineHeight * 0.68, dividerColor)
                fittedText(context.x + width * 0.630, y, width * 0.055, row.detailLabel or "",
                    mutedColor, false, textSize * 0.95)
                fittedText(context.x + width * 0.690, y, width * 0.310, row.detailText,
                    CLOGGING_SOURCE_COLORS.value, false, textSize * 0.95)
            end
        else
            fittedText(context.x, y, width, row.text, row.color or mutedColor, false, textSize * 0.85)
        end
        y = y - (row.height or 1.0) * lineHeight
    end
end

-- =====================================================================================
--                              DEBUG HUD ACTIVE
-- =====================================================================================

function M.renderActiveVehicleDebugCache(self, cache)
    if cache == nil then
        return
    end

    local background = cache.background
    if background ~= nil and background.path ~= nil then
        local color = background.color or {0, 0, 0, 0.7}
        self:drawPanelBackground(
            background.path,
            background.x,
            background.y,
            background.width,
            background.height,
            color
        )
    end

    local hoverId = self.debugMouse ~= nil and self.debugMouse.hoverId or nil
    if hoverId ~= nil and cache.buttons ~= nil then
        for _, buttonRect in ipairs(cache.buttons) do
            if buttonRect.id == hoverId then
                drawFilledRect(buttonRect.x, buttonRect.y, buttonRect.width, buttonRect.height, 1, 1, 1, 0.09)
                break
            end
        end
    end

    for _, rectangle in ipairs(cache.rectangles or {}) do
        local color = rectangle.color or {1, 1, 1, 1}
        drawFilledRect(
            rectangle.x,
            rectangle.y,
            rectangle.width,
            rectangle.height,
            color[1],
            color[2],
            color[3],
            color[4] or 1
        )
    end

    local commands = cache.commands
    if commands == nil or #commands == 0 then
        return
    end

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)

    local lastBold = nil
    for _, command in ipairs(commands) do
        local isBold = command.bold == true
        if lastBold ~= isBold then
            setTextBold(isBold)
            lastBold = isBold
        end

        local color = command.color or {1, 1, 1, 1}
        setTextColor(color[1], color[2], color[3], color[4] or 1)
        renderText(command.x, command.y, command.size, command.text or "")
    end

    if lastBold then
        setTextBold(false)
    end

    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                              DIESEL START DIAGNOSTICS
-- =====================================================================================

local STARTER_COLORS = {
    title = {0.82, 0.90, 1.0, 1},
    label = {0.66, 0.72, 0.79, 1},
    drive = {0.48, 0.78, 1.0, 1},
    ignition = {1.0, 0.72, 0.34, 1},
    good = {0.46, 0.86, 0.58, 1},
    low = {1.0, 0.47, 0.37, 1},
    bar = {0.13, 0.14, 0.17, 0.95},
    card = {0.06, 0.08, 0.11, 0.50}
}

local STARTER_RESULT_KEYS = {
    ["SPIN UP"] = "spin_up",
    ["LOW RPM"] = "low_rpm",
    ["LOW PRESSURE"] = "low_pressure",
    ["LOW TEMP"] = "low_temperature",
    ["NO FUEL"] = "no_fuel",
    ["INJECTION POWER"] = "injection_power",
    ["AIR LOCK"] = "air_lock",
    ["LOW FUEL PRESSURE"] = "low_fuel_pressure",
    ["POOR SPRAY"] = "poor_spray",
    ["POWER LOSS"] = "power_loss",
    CRANKING = "cranking",
    FIRING = "firing",
    PASSED = "catch",
    CATCH = "catch",
    ["RUN UP"] = "run_up",
    STALLED = "stalled",
    RELEASED = "released"
}

local STARTER_FUEL_PROFILE_KEYS = {
    mechanical = "fuel_mechanical",
    electronic = "fuel_electronic",
    commonRail = "fuel_common_rail"
}

local function starterPanelText(key)
    return (g_i18n:getText("ads_debug_start_" .. key))
end

local function starterResultText(result)
    local key = STARTER_RESULT_KEYS[result]
    return key ~= nil and starterPanelText(key) or "-"
end

local function formatStarterValue(value, format, unit, scale)
    if type(value) ~= "number" then return "-" end
    local number = string.format(format, value * (scale or 1))
    return unit ~= nil and number .. " " .. unit or number
end

local function getStarterPanelStatus(vehicle, spec, runtime, drive)
    if drive ~= nil then return starterResultText(drive.result or "CRANKING") end
    if spec.depletedStarterPlayed then return starterPanelText("battery_depleted") end
    if spec.starterTest ~= nil then return starterPanelText("preview") end
    if runtime ~= nil and STARTER_RESULT_KEYS[runtime.status] ~= nil then
        return starterResultText(runtime.status)
    end
    if spec.isCranking then return starterPanelText("starter_active") end
    if vehicle:getIsMotorStarted() then return starterPanelText("running") end
    return starterPanelText("ready")
end

function M.drawStarterPanel(hud)
    local vehicle = hud.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end

    local now = g_currentMission.time or g_time or 0
    local cache = hud.starterDebugCache
    if cache ~= nil and now >= cache.lastUpdateTime and now - cache.lastUpdateTime < ADS_Config.SPECIALIZATION.UPDATE_DELAY then
        M.renderActiveVehicleDebugCache(hud, cache)
        return
    end

    local runtime = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    local drive = runtime and runtime.drive
    local last = spec.starterDebugLast
    local sample = drive or last or {}
    local fuel = sample.fuel
    local hasCombustion = sample.cylinders ~= nil
    local f = formatStarterValue
    local t = starterPanelText
    local colors = STARTER_COLORS
    local x, top, width = 0.560, 0.845, 0.413
    local padding, gap, line = 0.008, 0.006, 0.016
    local size = hud.text.normalSize
    local cardWidth = (width - 2 * padding - gap) * 0.5
    local left, right = x + padding, x + padding + cardWidth + gap
    local cardTop = top - line * (sample.motorSoundIndex and 4.1 or 3.1)
    local cardHeight = line * 13.4
    local cardBottom = cardTop - cardHeight
    local combustionTop = cardBottom - gap
    local combustionHeight = line * 4.65
    local detailsBottom = hasCombustion and combustionTop - combustionHeight or cardBottom
    local fuelTop = detailsBottom - gap
    local fuelHeight = line * 5.9
    local panelEnd = fuel ~= nil and fuelTop - fuelHeight or detailsBottom
    local after = not drive and (spec.dieselAfterStart or last and last.afterStart)
    local afterTop, afterHeight = panelEnd - gap, line * 5.9
    local bottom = (after and afterTop - afterHeight or panelEnd) - padding
    cache = {
        lastUpdateTime = now,
        background = {path = hud.panelBackgroundRounded, x = x, y = bottom,
            width = width, height = top - bottom, color = {0, 0, 0, 0.78}},
        commands = {},
        rectangles = {}
    }

    local function text(textX, textY, value, color, bold, maxWidth, scale)
        local textSize = size * (scale or 1)
        setTextBold(bold == true)
        local measured = getTextWidth(textSize, value)
        if measured > maxWidth then
            textSize = textSize * maxWidth / measured
        end
        table.insert(cache.commands, {x = textX, y = textY, text = value, size = textSize, color = color, bold = bold})
    end

    local function rect(rectX, rectY, rectWidth, rectHeight, color)
        table.insert(cache.rectangles, {x = rectX, y = rectY, width = rectWidth, height = rectHeight, color = color})
    end

    local function metric(column, row, key, value, color, sectionTop)
        local y = (sectionTop or cardTop) - line * row
        local valueOffset = cardWidth * 0.56
        text(column + padding, y, t(key), colors.label, false, valueOffset - padding * 1.5, 0.95)
        text(column + valueOffset, y, value, color, false, cardWidth - valueOffset - padding)
    end

    local function gauge(column, row, value, maximum, marker, color, sectionTop)
        local barX, barY = column + padding, (sectionTop or cardTop) - line * row
        local barWidth, barHeight = cardWidth - 2 * padding, line * 0.22
        rect(barX, barY, barWidth, barHeight, colors.bar)
        local amount = value ~= nil and math.clamp(value / maximum, 0, 1) or 0
        if amount > 0 then rect(barX, barY, barWidth * amount, barHeight, color) end
        if marker ~= nil then
            local markerX = barX + (barWidth - 0.001) * math.clamp(marker / maximum, 0, 1)
            rect(markerX, barY - barHeight * 0.25, 0.001, barHeight * 1.5, colors.title)
        end
    end

    local sampleLabel = t("waiting")
    local sampleColor = colors.label
    if drive ~= nil then
        sampleLabel, sampleColor = t("live"), colors.drive
    elseif last ~= nil then
        sampleLabel = string.format(t("last_attempt"), starterResultText(last.result))
        sampleColor = last.result == "CATCH" and colors.good or colors.ignition
    end
    text(left, top - padding, t("title"), colors.title, true, width - padding * 2, 1.35)
    text(left, top - line * 1.55, getStarterPanelStatus(vehicle, spec, runtime, drive), colors.title, true, cardWidth)
    text(right, top - line * 1.55, sampleLabel, sampleColor, true, cardWidth)
    if drive == nil and last ~= nil and last.lastReason ~= last.result and STARTER_RESULT_KEYS[last.lastReason] ~= nil then
        local previousStatus = string.format(t("before_end"), starterResultText(last.lastReason))
        text(left, top - line * 2.45, previousStatus, colors.ignition, false, cardWidth)
    end
    if drive ~= nil or last ~= nil then
        text(right, top - line * 2.45, f(sample.elapsedMs, "%.2f", t("unit_seconds"), 0.001),
            sampleColor, false, cardWidth)
    end
    if sample.motorSoundIndex then
        local y = top - line * 3.35
        local source = t("motor_stock")
        if sample.motorSoundFile then
            local file = sample.motorSoundFile:match("[^/\\]+$") or sample.motorSoundFile
            source = string.format("#%d  %s", sample.motorSoundIndex, file)
        end
        local offset = cardWidth * 0.56
        text(left, y, t("motor_sound"), colors.label, false, offset - gap)
        text(left + offset, y, source, colors.drive, true, width - 2 * padding - offset)
    end
    rect(left, cardBottom, cardWidth, cardHeight, colors.card)
    rect(right, cardBottom, cardWidth, cardHeight, colors.card)
    text(left + padding, cardTop - line * 0.45, t("drive"), colors.drive, true, cardWidth - 2 * padding)
    text(right + padding, cardTop - line * 0.45, t("compression"), colors.ignition, true, cardWidth - 2 * padding)

    local batterySoc, batteryTemp
    if drive == nil and last ~= nil then
        batterySoc, batteryTemp = last.batterySoc, last.batteryTempC
    else
        batterySoc = spec.batterySoc
        batteryTemp = ADS_Electrical.getBatteryTemperatureC(vehicle)
    end
    local voltsUnit, rpmUnit, turnsUnit = t("unit_volt"), t("unit_rpm"), t("unit_turns")
    local ampsUnit = g_i18n:getText("ads_unit_ampere")
    local powerUnit = g_i18n:getText("ads_unit_kilowatt")
    local voltage, speedTarget, speedMarker = sample.volts, sample.targetRpm, sample.minimum
    local speedLabel, secondarySpeedLabel, secondarySpeed = "speed_target", "minimum_speed", sample.minimum
    local power = voltage ~= nil and sample.amps ~= nil and (voltage * sample.amps / 1000) or nil
    if sample.runUp then
        -- The last loaded voltage belongs to cranking. The starter is disconnected now.
        voltage, power = nil, 0
        speedTarget, speedMarker = sample.idleRpm, sample.idleRpm
        speedLabel, secondarySpeedLabel, secondarySpeed = "idle_speed_target", "starter_speed", sample.starterRpm
    end
    metric(left, 1.5, "battery_charge", f(batterySoc, "%.1f%%", nil, 100), colors.drive)
    metric(left, 2.65, "battery_temperature", f(batteryTemp, "%.1f", "°C"), colors.drive)
    metric(left, 3.8, "voltage", f(voltage, "%.2f", voltsUnit), colors.drive)
    metric(left, 4.95, "current", f(sample.amps, "%.0f", ampsUnit), colors.drive)
    metric(left, 6.1, "power", f(power, "%.2f", powerUnit), colors.drive)
    metric(left, 7.25, "oil_drag", f(sample.drag, "%.3f"), colors.drive)
    metric(left, 8.4, speedLabel, f(sample.rpm, "%.0f") .. " / " .. f(speedTarget, "%.0f", rpmUnit), colors.drive)
    metric(left, 9.55, secondarySpeedLabel, f(secondarySpeed, "%.0f", rpmUnit), colors.drive)
    local ratedRpm = ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
    gauge(left, 10.65, sample.rpm, math.max(ratedRpm, sample.rpm or 0, speedTarget or 0, speedMarker or 0, 1),
        speedMarker, colors.drive)
    metric(left, 11.6, "shaft_turns", f(sample.turns, "%.2f", turnsUnit), colors.drive)

    metric(right, 1.5, "engine_ambient",
        f(sample.engineC, "%.1f") .. " / " .. f(sample.ambientC, "%.1f", "°C"), colors.ignition)
    metric(right, 2.4, "intake", f(sample.intakeC, "%.1f", "°C"), colors.ignition)
    metric(right, 3.3, "retained_heat", f(sample.retainedHeatC, "%+.1f", "°C"), colors.ignition)
    metric(right, 4.2, "preheat_assist", f(sample.assist, "%.0f%%", nil, 100), colors.ignition)
    metric(right, 5.1, "cylinder_seal", f(sample.seal, "%.0f%%", nil, 100), colors.ignition)
    metric(right, 6, "effective_ratio", f(sample.compressionRatio, "%.2f : 1"), colors.ignition)
    metric(right, 6.9, "pressure_minimum",
        f(sample.pressureBar, "%.1f") .. " / " .. f(sample.minPressureBar, "%.1f", t("unit_bar_abs")), colors.ignition)
    metric(right, 7.8, "charge_warming", f(sample.heatC, "%+.1f", "°C"), colors.ignition)
    metric(right, 8.7, "compressed_air", f(sample.airC, "%.1f", "°C"), colors.ignition)
    metric(right, 9.6, "glow_heat", f(sample.glowC, "%+.1f", "°C"), colors.ignition)
    local effectiveTemp = sample.airC ~= nil and sample.glowC ~= nil and (sample.airC + sample.glowC) or nil
    metric(right, 10.5, "temperature_target",
        f(effectiveTemp, "%.1f") .. " / " .. f(sample.ignitionC, "%.1f", "°C"), colors.ignition)
    local marginColor = colors.label
    if sample.marginC ~= nil then marginColor = sample.marginC >= 0 and colors.good or colors.low end
    metric(right, 11.4, "ignition_margin", f(sample.marginC, "%+.1f", "°C"), marginColor)
    local cylinder = spec.components and spec.components.cylinderPistonCranktrain
    metric(right, 12.3, "cylinder_resource", f(cylinder and cylinder.resource, "%.0f%%", nil, 100), colors.ignition)

    if hasCombustion then
        rect(left, detailsBottom, width - 2 * padding, combustionHeight, colors.card)
        text(left + padding, combustionTop - line * 0.45, t("combustion"), colors.ignition, true, width - 4 * padding)
        metric(left, 1.5, "cylinder_count", f(sample.cylinders, "%.0f"), colors.ignition, combustionTop)
        metric(right, 1.5, "fires_per_stroke",
            f(sample.fireCount, "%.0f") .. " / " .. f(sample.strokeCount, "%.0f"), colors.ignition, combustionTop)
        metric(left, 2.4, "combustion_speed", f(sample.fireRpm, "%+.0f", rpmUnit), colors.ignition, combustionTop)
        metric(right, 2.4, "last_combustion_impulse", f(sample.lastKickRpm, "%+.0f", rpmUnit), colors.ignition, combustionTop)
        metric(left, 3.3, "takeover_speed", f(sample.catchRpm, "%.0f", rpmUnit), colors.ignition, combustionTop)
        metric(right, 3.3, "progress", f(sample.progress, "%.0f%%", nil, 100), colors.ignition, combustionTop)
        gauge(right, 4.15, sample.progress, 1, nil, colors.ignition, combustionTop)
    end

    if fuel ~= nil then
        rect(left, fuelTop - fuelHeight, width - 2 * padding, fuelHeight, colors.card)
        text(left + padding, fuelTop - line * 0.45, t("fuel"), colors.drive, true, width - 4 * padding)
        local profileKey = STARTER_FUEL_PROFILE_KEYS[fuel.kind]
        local profile = profileKey ~= nil and t(profileKey) or "-"
        if fuel.inferred and profileKey ~= nil then
            profile = string.format(t("fuel_inferred"), profile)
        end
        local readiness, readinessColor = "-", colors.label
        if fuel.ready ~= nil then
            readiness = t(fuel.ready and "fuel_available" or "fuel_unavailable")
            readinessColor = fuel.ready and colors.good or colors.low
        end
        local barUnit = g_i18n:getText("ads_vs_unit_bar")
        metric(left, 1.5, "fuel_profile", profile, colors.drive, fuelTop)
        metric(right, 1.5, "fuel_injection", readiness, readinessColor, fuelTop)
        metric(left, 2.4, "fuel_pump", f(fuel.pump, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(right, 2.4, "fuel_pressure",
            f(fuel.pressureBar, "%.1f") .. " / " .. f(fuel.minimumBar, "%.1f", barUnit), colors.drive, fuelTop)
        metric(left, 3.3, "fuel_filter", f(fuel.restriction, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(right, 3.3, "fuel_spray", f(fuel.spray, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(left, 4.2, "fuel_air", f(fuel.air, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(right, 4.2, "fuel_dose", f(fuel.delivery, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(left, 5.1, "fuel_unburned", f(fuel.unburned, "%.0f%%", nil, 100), colors.drive, fuelTop)
        metric(right, 5.1, "fuel_heat_penalty", f(fuel.penaltyC, "%+.1f", "°C"), colors.ignition, fuelTop)
    end

    if after then
        local color = after.stalled and colors.low or after.stable and colors.good or colors.ignition
        local title = after.stalled and "stalled" or after.stable and "after_stable"
            or after.timedOut and "after_timeout" or "after_start"
        rect(left, afterTop - afterHeight, width - 2 * padding, afterHeight, colors.card)
        text(left + padding, afterTop - line * 0.45, t(title), color, true, cardWidth - 2 * padding)
        local elapsedMs = after.timedOut and after.runningMs or after.elapsedMs
        local clock = f(elapsedMs, "%.2f", t("unit_seconds"), 0.001)
        if spec.dieselAfterStart and after.strokes > 0 then clock = t("live") .. "  " .. clock end
        text(right + padding, afterTop - line * 0.45, clock, color, true, cardWidth - 2 * padding)
        metric(left, 1.5, "idle_speed_target", f(after.rpm, "%.0f") .. " / " .. f(after.idleRpm, "%.0f", rpmUnit), colors.drive, afterTop)
        metric(right, 1.5, "fires_per_stroke", f(after.strokes - after.misses, "%.0f") .. " / " .. f(after.strokes, "%.0f"), color, afterTop)
        metric(left, 2.4, "wall_warming", f(after.wallRiseC, "%+.1f", "°C"), color, afterTop)
        metric(right, 2.4, "misses", f(after.misses, "%.0f"), color, afterTop)
        metric(left, 3.3, "charge_warming", f(after.heatC, "%+.1f", "°C"), color, afterTop)
        metric(right, 3.3, "fire_chance", f(after.fireChance, "%.1f%%", nil, 100), color, afterTop)
        metric(left, 4.2, "ignition_margin", f(after.marginC, "%+.1f", "°C"), color, afterTop)
        metric(right, 4.2, "fuel_air", f(after.fuel.air, "%.1f%%", nil, 100), colors.drive, afterTop)
        local injected = after.burned + after.unburned
        metric(left, 5.1, "fuel_spray", f(after.fuel.spray, "%.1f%%", nil, 100), colors.drive, afterTop)
        metric(right, 5.1, "burned_share", f(injected > 0 and after.burned / injected, "%.1f%%", nil, 100), color, afterTop)
    end

    hud.starterDebugCache = cache
    M.renderActiveVehicleDebugCache(hud, cache)
end

local function addDebugLine(target, text, color, style)
    table.insert(target, {
        text = text,
        color = color or {1, 1, 1, 1},
        sizeScale = 1.0
    })
end

local function packDebugEntries(entries, maxPerLine, color, sizeScale)
    local lines = {}
    if #entries == 0 then
        addDebugLine(lines, "None", color, sizeScale)
        return lines
    end

    local lineEntries = {}
    for i, entry in ipairs(entries) do
        table.insert(lineEntries, entry)
        if #lineEntries >= maxPerLine or i == #entries then
            addDebugLine(lines, table.concat(lineEntries, ", "), color, sizeScale)
            lineEntries = {}
        end
    end

    return lines
end

local function debugListToString(list)
    if list == nil or #list == 0 then
        return "-"
    end
    return table.concat(list, ",")
end

local function localizeDebugValue(value)
    if value == nil then
        return "-"
    end

    if type(value) == "boolean" then
        local key = value and "ads_ws_option_yes" or "ads_ws_option_no"
        if g_i18n ~= nil and g_i18n.hasText ~= nil and g_i18n:hasText(key) then
            return g_i18n:getText(key)
        end
        return tostring(value)
    end

    local key = tostring(value)
    if key == "" then
        return "-"
    end

    if g_i18n ~= nil and g_i18n.hasText ~= nil then
        if g_i18n:hasText(key) then
            return g_i18n:getText(key)
        end
        return key
    end

    return key
end

local function formatDebugNumeric(value, precision)
    local number = tonumber(value)
    if number == nil then return "-" end
    return string.format("%." .. tostring(precision or 2) .. "f", number)
end

local function getStateEntryLabel(id, definition)
    if definition ~= nil and definition.name ~= nil then
        local label = localizeDebugValue(definition.name)
        if label ~= nil and label ~= "" and label ~= "-" then
            return label
        end
    end
    return (string.gsub(tostring(id or "?"), "_", " "))
end

local function getNextEffectThreshold(definition, progress)
    local nextThreshold = nil
    for _, effectDefinition in ipairs(definition ~= nil and definition.effects or {}) do
        local startProgress = tonumber(effectDefinition.startProgress)
        if startProgress ~= nil
            and startProgress > progress
            and (nextThreshold == nil or startProgress < nextThreshold) then
            nextThreshold = startProgress
        end
    end
    return nextThreshold
end

local function formatRatePerHour(rate)
    if rate == nil then
        return "n/a", {0.55, 0.58, 0.63, 1}
    elseif rate > 0.000001 then
        return string.format("%+.1f%%/h", rate * 100), {1.0, 0.72, 0.55, 1}
    elseif rate < -0.000001 then
        return string.format("%+.1f%%/h", rate * 100), {0.6, 0.9, 0.6, 1}
    end
    return "+0.0%/h", {0.62, 0.66, 0.72, 1}
end

local function getFactorIntensityColor(intensity)
    local t = math.clamp(tonumber(intensity) or 0, 0, 1)
    if t <= 0.0001 then
        return {0.46, 0.49, 0.54, 0.82}
    elseif t < 0.25 then
        return {0.42, 0.76, 1.00, 1}
    elseif t < 0.50 then
        return {1.00, 0.86, 0.30, 1}
    elseif t < 0.75 then
        return {1.00, 0.55, 0.16, 1}
    end
    return {1.00, 0.24, 0.18, 1}
end

local function buildStateLines(header, rows)
    local lines = {
        {text = header, color = {0.82, 0.90, 1.0, 1}, sizeScale = 1.0, bold = true}
    }
    for _, row in ipairs(rows) do
        table.insert(lines, {
            text = row.label,
            color = row.color,
            sizeScale = 0.95,
            stateRow = {
                progress = row.progress,
                barColor = row.barColor,
                valueText = row.valueText,
                rateText = row.rateText,
                rateColor = row.rateColor,
                paramsText = row.paramsText
            }
        })
    end
    return lines
end

local function getImplementProfileLabel(capabilities)
    if capabilities == nil then return "none" end
    return capabilities.isTractorFrontLoader == true and "frontLoader" or (capabilities.seeding ~= nil and capabilities.seeding.method or tostring(capabilities.tillageProfile or "none"))
end

local function collectSupportedImplements(implementObjects, isServer)
    local result = {supported = {}, withComponents = {}}
    local seenKeys = {}
    for idx, implObj in ipairs(implementObjects or {}) do
        local implSpec = implObj ~= nil and implObj.spec_AdvancedDamageSystemImplement or nil
        local supportsSimulation = implSpec ~= nil and implSpec.isExcluded ~= true
            and (implObj.getIsADSExcluded == nil or not implObj:getIsADSExcluded())
        local hasLoaderComponents = implSpec ~= nil and implSpec.isExcluded ~= true and implSpec.isExcludedByPlayer ~= true
            and implSpec.implementCapabilities ~= nil and implSpec.implementCapabilities.isTractorFrontLoader == true
            and type(implSpec.components) == "table" and next(implSpec.components) ~= nil
        if supportsSimulation or hasLoaderComponents then
            local snapshot = (isServer == true
                and AdvancedDamageSystemImplement ~= nil
                and AdvancedDamageSystemImplement.getDebugSnapshot ~= nil)
                and AdvancedDamageSystemImplement.getDebugSnapshot(implObj)
                or nil
            local name = (snapshot ~= nil and snapshot.name)
                or (implObj.getFullName ~= nil and implObj:getFullName())
                or (implObj.getName ~= nil and implObj:getName())
                or tostring(implObj.uniqueId or "implement")
            local baseKey = tostring((snapshot ~= nil and snapshot.uniqueId) or implObj.uniqueId or name)
            local key = baseKey
            if seenKeys[key] == true then
                key = baseKey .. "#" .. tostring(idx)
            end
            seenKeys[key] = true
            local description = {
                vehicle = implObj,
                spec = implSpec,
                key = key,
                name = tostring(name),
                snapshot = snapshot
            }
            if supportsSimulation then table.insert(result.supported, description) end
            table.insert(result.withComponents, description)
        end
    end
    return result
end

local function collectMachineStates(targetSpec, runtimeStateIds, loader)
    local breakdownRows = {}
    local stateRows = {}
    if targetSpec ~= nil then
        for id, breakdown in pairs(targetSpec.activeBreakdowns or {}) do
            breakdown = type(breakdown) == "table" and breakdown or {}
            local definition = ADS_VehiclePerformance ~= nil
                and ADS_VehiclePerformance.getConditionDefinition ~= nil
                and ADS_VehiclePerformance.getConditionDefinition(id)
                or nil
            local progress = math.clamp(tonumber(breakdown.breakdownProgress) or 0, 0, 1)
            local componentKind = ADS_VehiclePerformance ~= nil
                and ADS_VehiclePerformance.CONDITION_KINDS ~= nil
                and ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
                or nil
            local isBreakdown = definition == nil
                or (componentKind ~= nil and definition.kind == componentKind)
            local params = {}
            local rate = nil

            if isBreakdown then
                local componentId = breakdown.componentId
                    or (definition ~= nil and definition.componentId)
                    or nil
                local componentDefinition = componentId ~= nil
                    and ADS_Components ~= nil
                    and ADS_Components.getComponentDefinition ~= nil
                    and ADS_Components.getComponentDefinition(componentId)
                    or nil
                if componentDefinition ~= nil then
                    table.insert(params, "component: " .. getComponentDebugName(componentDefinition))
                end
                local componentDebug = componentId ~= nil and targetSpec.componentDebug ~= nil
                    and targetSpec.componentDebug[componentId]
                    or nil
                if componentDebug ~= nil then
                    local progressMultiplier = math.max(
                        tonumber(definition ~= nil and definition.progressMultiplier or nil) or 1.0,
                        0
                    )
                    rate = math.max(tonumber(componentDebug.breakdownProgressRatePerHour) or 0, 0)
                        * progressMultiplier
                end
            else
                table.insert(params, (runtimeStateIds ~= nil and runtimeStateIds[id] == true) and "runtime" or "installed")
                local stateDebug = targetSpec.stateProgressDebug ~= nil and targetSpec.stateProgressDebug[id] or nil
                if stateDebug ~= nil then
                    rate = tonumber(stateDebug.ratePerHour)
                    local targetProgress = tonumber(stateDebug.targetProgress)
                    if targetProgress ~= nil and math.abs(targetProgress - progress) > 0.005 then
                        table.insert(params, string.format(
                            "target @ %d%%",
                            math.floor(targetProgress * 100 + 0.5)
                        ))
                    end
                end
            end

            if breakdown.isVisible ~= true then
                table.insert(params, "hidden")
            end
            if breakdown.isSelectedForRepair == true then
                table.insert(params, "marked for repair")
            end
            local nextThreshold = getNextEffectThreshold(definition, progress)
            if nextThreshold ~= nil then
                table.insert(params, string.format(
                    "next effect @ %d%%",
                    math.floor(nextThreshold * 100 + 0.5)
                ))
            end

            local rateText, rateColor = formatRatePerHour(rate)
            local row = {
                id = tostring(id or "?"),
                label = getStateEntryLabel(id, definition),
                color = isBreakdown and {1, 0.8, 0.8, 1} or {0.8, 0.9, 1, 1},
                progress = progress,
                barColor = getRemainingValueColor(1 - progress),
                valueText = string.format("%.1f%%", progress * 100),
                rateText = rateText,
                rateColor = rateColor,
                paramsText = table.concat(params, " | ")
            }
            table.insert(isBreakdown and breakdownRows or stateRows, row)
        end
    end
    if loader ~= nil and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.resolveEffect ~= nil then
        local boomEffects = {
            HYDRAULIC_OIL_CONSUMPTION_MODIFIER = {"Boom oil loss", "oil consumption +%.0f%%", 100},
            WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT = {"Cylinder leakage", "%.1f%% flow at relief", 100},
            WORK_EQUIPMENT_HOLD_DRIFT_EFFECT = {"Boom hold loss", "%.1f%% holding strength loss", 100},
            WORK_EQUIPMENT_BACKLASH_EFFECT = {"Boom backlash", "%.0f ms reversal delay", 1},
            WORK_EQUIPMENT_STICKING_EFFECT = {"Boom sticking", "sticking strength %.2f", 1},
            WORK_EQUIPMENT_SPEED_MODIFIER = {"Boom speed", "%+.0f%% actuator speed", 100}
        }
        for id, display in pairs(boomEffects) do
            local effect = ADS_VehiclePerformance.resolveEffect(loader, id)
            local value = effect ~= nil and tonumber(effect.value) or 0
            if value ~= 0 then
                local progress = math.clamp(tonumber(effect.severity) or 0, 0, 1)
                local rateText, rateColor = formatRatePerHour(nil)
                table.insert(stateRows, {
                    id = id,
                    label = display[1],
                    color = {0.8, 0.9, 1, 1},
                    progress = progress,
                    barColor = getRemainingValueColor(1 - progress),
                    valueText = string.format("%.1f%%", progress * 100),
                    rateText = rateText,
                    rateColor = rateColor,
                    paramsText = string.format(display[2], value * display[3])
                })
            end
        end
    end
    table.sort(breakdownRows, function(a, b) return a.id < b.id end)
    table.sort(stateRows, function(a, b) return a.id < b.id end)

    return {
        breakdownRows = breakdownRows,
        stateRows = stateRows,
        breakdownLines = buildStateLines("Breakdowns", breakdownRows),
        stateLines = buildStateLines("Other States", stateRows)
    }
end

local function collectMachineEffects(targetVehicle)
    local effectEntries = {}
    if targetVehicle ~= nil and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.resolveEffect ~= nil then
        for id, _ in pairs(ADS_VehiclePerformance.EffectRegistry or {}) do
            local effect = ADS_VehiclePerformance.resolveEffect(targetVehicle, id)
            if effect ~= nil then
                local contributionEntries = {}
                for index, contribution in ipairs(effect.contributions or {}) do
                    local source = contribution.source or {}
                    local sourceName = tostring(source.kind or "unknown")
                    if source.kind == "wear" then
                        sourceName = "wear:" .. tostring(source.componentId)
                    elseif source.kind == "breakdown" then
                        sourceName = "breakdown:" .. tostring(source.breakdownId)
                    end
                    local winner = effect.winnerContributionIndex == index and "*" or ""
                    table.insert(contributionEntries, string.format(
                        "%s%s=%.2f@%.2f",
                        winner,
                        sourceName,
                        tonumber(contribution.value) or 0,
                        tonumber(contribution.severity) or 0
                    ))
                end
                table.sort(contributionEntries)
                local effectValue = type(effect.value) == "boolean"
                    and tostring(effect.value)
                    or string.format("%.2f", tonumber(effect.value) or 0)
                local runtime = ADS_VehiclePerformance.getEffectRuntime ~= nil
                    and ADS_VehiclePerformance.getEffectRuntime(targetVehicle, id)
                    or nil
                local runtimeDetails = ""
                if runtime ~= nil and id == "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT" then
                    runtimeDetails = string.format(
                        " lockup{active:%s target:%s loss:%s speed:%s load:%s torque:%s lost:%shp rpmSlip:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.targetTorqueLoss, 3),
                        formatDebugNumeric(runtime.appliedTorqueLoss, 3),
                        formatDebugNumeric(runtime.speedRatio, 3),
                        formatDebugNumeric(runtime.loadFactor, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1),
                        formatDebugNumeric(runtime.slipRatio, 3)
                    )
                elseif runtime ~= nil and id == "TRANSMISSION_INTERNAL_DRAG_EFFECT" then
                    runtimeDetails = string.format(
                        " drag{active:%s target:%s loss:%s speed:%s factor:%s load:%s torque:%s lost:%shp heat:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.targetTorqueLoss, 3),
                        formatDebugNumeric(runtime.appliedTorqueLoss, 3),
                        formatDebugNumeric(runtime.speedRatio, 3),
                        formatDebugNumeric(runtime.speedFactor, 3),
                        formatDebugNumeric(runtime.loadFactor, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1),
                        formatDebugNumeric(runtime.extraHeat, 3)
                    )
                elseif runtime ~= nil and (id == "DRIVE_AXLE_DRAG_EFFECT" or id == "FINAL_DRIVE_DRAG_EFFECT") then
                    runtimeDetails = string.format(
                        " finalDrag{active:%s target:%s loss:%s speed:%s torque:%s lost:%shp heat:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.targetTorqueLoss, 3),
                        formatDebugNumeric(runtime.appliedTorqueLoss, 3),
                        formatDebugNumeric(runtime.speedRatio, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1),
                        formatDebugNumeric(runtime.extraHeat, 3)
                    )
                elseif runtime ~= nil and (id == "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT" or id == "FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT") then
                    runtimeDetails = string.format(
                        " finalInterrupt{active:%s status:%s timer:%s amplitude:%s torque:%s lost:%shp}",
                        tostring(runtime.active == true),
                        tostring(runtime.status or "IDLE"),
                        formatDebugNumeric(runtime.timer, 0),
                        formatDebugNumeric(runtime.amplitude, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1)
                    )
                elseif runtime ~= nil and id == "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT" then
                    runtimeDetails = string.format(
                        " finalTransfer{active:%s loss:%s torque:%s lost:%shp}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.appliedTorqueLoss, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1)
                    )
                elseif runtime ~= nil and id == "GEAR_STAGE_UNAVAILABLE_EFFECT" then
                    if ADS_VehiclePerformance.getGearStageDiagnostics ~= nil then
                        runtime = ADS_VehiclePerformance.getGearStageDiagnostics(targetVehicle) or runtime
                    end
                    runtimeDetails = string.format(
                        " stages{F:[%s] R:[%s] requested:%s selected:%s direction:%s}",
                        debugListToString(runtime.blockedForward),
                        debugListToString(runtime.blockedReverse),
                        formatDebugNumeric(runtime.lastRequestedStage, 0),
                        formatDebugNumeric(runtime.lastSelectedStage, 0),
                        tostring(runtime.lastDirection or "-")
                    )
                elseif runtime ~= nil and id == "CVT_SLIP_EFFECT" then
                    runtimeDetails = string.format(
                        " upper{active:%s target:%s loss:%s speed:%s load:%s torque:%s lost:%shp}",
                        tostring(runtime.upperSlipActive == true),
                        formatDebugNumeric(runtime.targetTorqueLoss, 3),
                        formatDebugNumeric(runtime.appliedTorqueLoss, 3),
                        formatDebugNumeric(runtime.speedRatio, 3),
                        formatDebugNumeric(runtime.loadFactor, 3),
                        formatDebugNumeric(runtime.lossTorque, 1),
                        formatDebugNumeric(runtime.lostPowerHp, 1)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_WORK_AREA_SKIP" then
                    runtimeDetails = string.format(
                        " skip{status:%s mode:%s pos:%s width:%s}",
                        tostring(runtime.status or "IDLE"),
                        formatDebugNumeric(runtime.mode, 0),
                        formatDebugNumeric(runtime.pos, 2),
                        formatDebugNumeric(runtime.stripWidth, 2)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_SIDE_PULL" then
                    runtimeDetails = string.format(
                        " sidePull{active:%s force:%skN dir:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.appliedForceKn, 2),
                        formatDebugNumeric(runtime.direction, 0)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_DRAFT_FORCE_MODIFIER" then
                    runtimeDetails = string.format(
                        " draft{active:%s base:%skN cur:%skN max:%skN mult:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.baseForceKn, 1),
                        formatDebugNumeric(runtime.appliedForceKn, 1),
                        formatDebugNumeric(runtime.maxForceKn, 1),
                        formatDebugNumeric(runtime.multiplier, 2)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER" then
                    runtimeDetails = string.format(
                        " speedLimit{active:%s base:%s cur:%s km/h}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.baseLimitKmh, 1),
                        formatDebugNumeric(runtime.appliedLimitKmh, 1)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER" then
                    runtimeDetails = string.format(
                        " hydSpeed{active:%s ch:%s tractor:%s impl:%s eff:%s}",
                        tostring(runtime.active == true),
                        tostring(runtime.channel or "-"),
                        formatDebugNumeric(runtime.tractorPerf, 2),
                        formatDebugNumeric(runtime.implPerf, 2),
                        formatDebugNumeric(runtime.effectivePerf, 2)
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_HYDRAULIC_LEAK_RATE" then
                    runtimeDetails = string.format(
                        " hydLeak{active:%s rate:+%s circuit:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.rate, 2),
                        tostring(runtime.circuit or "-")
                    )
                elseif runtime ~= nil and id == "IMPLEMENT_SEED_USAGE_MODIFIER" then
                    runtimeDetails = string.format(
                        " seedUsage{active:%s base:%s cur:%s mult:%s}",
                        tostring(runtime.active == true),
                        formatDebugNumeric(runtime.baseScale, 2),
                        formatDebugNumeric(runtime.appliedScale, 2),
                        formatDebugNumeric(runtime.multiplier, 2)
                    )
                end
                table.insert(effectEntries, string.format(
                    "%s<%s|%s|ch:%s> raw:%s value:%s sev:%s run:%s/%sms [%s]",
                    id,
                    tostring(effect.aggregation or "unknown"),
                    tostring(effect.kind or "unknown"),
                    tostring(effect.channel or "unknown"),
                    formatDebugNumeric(effect.rawValue, 3), effectValue, formatDebugNumeric(effect.severity, 3),
                    runtime ~= nil and tostring(runtime.status or "IDLE") or "-",
                    runtime ~= nil and formatDebugNumeric(runtime.timer, 0) or "-",
                    #contributionEntries > 0 and table.concat(contributionEntries, ";") or "unknown"
                ) .. runtimeDetails)
            end
        end
    end
    table.sort(effectEntries)
    return {
        effectEntries = effectEntries,
        effectLines = #effectEntries > 0 and packDebugEntries(effectEntries, 1, {0.8, 0.8, 1, 1}, 0.82) or {}
    }
end

local function buildImplementFactorsView(implementObjects, selectedKey)
    if AdvancedDamageSystemImplement == nil or AdvancedDamageSystemImplement.getDebugSnapshot == nil then
        return {blocks = {}, byVehicle = {}, lineCount = 0}
    end

    local blocks = {}
    local byVehicle = {}
    local lineCount = 0
    for _, implObj in ipairs(implementObjects or {}) do
        if implObj ~= nil and implObj.spec_AdvancedDamageSystemImplement ~= nil then
            local snapshot = AdvancedDamageSystemImplement.getDebugSnapshot(implObj)
            if snapshot ~= nil and snapshot.factors ~= nil and #snapshot.factors > 0 then
                local implKey = tostring(snapshot.uniqueId or implObj.uniqueId or snapshot.name)
                local entries = {}
                local selectedEntry = nil
                local activeCount = 0
                for _, entry in ipairs(snapshot.factors) do
                    local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
                    if intensity > 0.0001 then
                        activeCount = activeCount + 1
                    end
                    local selectionKey = implKey .. ":" .. tostring(entry.id)
                    local isSelected = selectionKey == selectedKey
                    local item = {
                        id = entry.id,
                        abbreviation = entry.abbreviation,
                        debugName = entry.debugName,
                        isEvent = entry.isEvent == true,
                        isPeakHold = entry.isPeakHold == true,
                        intensity = intensity,
                        color = getFactorIntensityColor(intensity),
                        diagnostic = entry.diagnostic,
                        formula = entry.formula,
                        selectionKey = selectionKey,
                        isSelected = isSelected
                    }
                    if isSelected then
                        selectedEntry = item
                    end
                    table.insert(entries, item)
                end

                local turnRadiusM = tonumber(snapshot.turnRadiusM) or 0
                local rText = (turnRadiusM > 0 and turnRadiusM < 999)
                    and string.format("%.1fm", turnRadiusM)
                    or "inf"

                local tempText = snapshot.ambientTemperature ~= nil
                    and string.format("%.1fC", tonumber(snapshot.ambientTemperature) or 0)
                    or "n/a"

                local inputsLine = string.format(
                    "Inputs: mode=%s | prof=%s | spd=%.1f/%.0f km/h (r=%.2f) | F=%.1f/%.1f | depth=%s | soil=%s surf=%s | wet=%.2f T=%s | stn=%d (m=%d, on=%d) | yaw=%.1f/s | curv=%.1f/m R=%s %s(%.2f) | pto=%d",
                    tostring(snapshot.operatingMode),
                    getImplementProfileLabel(snapshot.capabilities),
                    tonumber(snapshot.speedKmh) or 0,
                    tonumber(snapshot.rawSpeedLimitKmh) or 0,
                    tonumber(snapshot.speedRatio) or 0,
                    tonumber(snapshot.effectiveDraftForce) or 0,
                    tonumber(snapshot.maxForce) or 0,
                    tostring(snapshot.tillageDepthMode or "none"),
                    tostring(snapshot.groundTypeName or "NONE"),
                    tostring(snapshot.surfaceType or "none"),
                    tonumber(snapshot.groundWetness) or 0,
                    tempText,
                    tonumber(snapshot.stoneLevel) or 0,
                    snapshot.stoneMask and 1 or 0,
                    snapshot.stonesEnabled and 1 or 0,
                    tonumber(snapshot.yawRateDegPerSec) or 0,
                    tonumber(snapshot.turnCurvatureDegPerM) or 0,
                    rText,
                    tostring(snapshot.turnDirectionRelation or "sym"),
                    tonumber(snapshot.workAreaOffsetX) or 0,
                    snapshot.isPtoActive and 1 or 0
                )

                local bodyLineCount = 3.0 + #entries
                local block = {
                    vehicle = implObj,
                    implKey = implKey,
                    implName = tostring(snapshot.name),
                    operatingMode = snapshot.operatingMode,
                    activeCount = activeCount,
                    bodyLineCount = bodyLineCount,
                    inputsLine = inputsLine,
                    entries = entries,
                    selectedEntry = selectedEntry
                }
                table.insert(blocks, block)
                byVehicle[implObj] = block
                lineCount = lineCount + bodyLineCount
            end
        end
    end

    return {
        blocks = blocks,
        byVehicle = byVehicle,
        lineCount = lineCount
    }
end

local function drawSectionFittedText(ctx, xPos, yPos, baseSize, maxWidth, text, color, isBold)
    local size = baseSize
    local measuredWidth = getTextWidth(size, text)
    if measuredWidth > maxWidth and measuredWidth > 0 then
        size = size * maxWidth / measuredWidth
    end
    ctx.queueText(xPos, yPos, size, text, color, isBold == true)
end

local function drawImplementFactorsBlock(ctx, block)
    if block == nil then
        return
    end
    local lineHeight = ctx.lineHeight
    local textSize = ctx.textSize
    local y = ctx.topY

    ctx.queueRectangle(
        ctx.x,
        y - lineHeight * 0.15,
        ctx.width,
        math.max(lineHeight * 0.08, 0.0006),
        {0.34, 0.37, 0.42, 0.90}
    )
    y = y - lineHeight * 0.45

    drawSectionFittedText(ctx, ctx.x, y, textSize, ctx.width, block.inputsLine, {0.82, 0.90, 0.86, 1}, false)
    y = y - lineHeight

    local maxNameWidth = 0
    for _, entry in ipairs(block.entries) do
        maxNameWidth = math.max(
            maxNameWidth,
            getTextWidth(textSize, tostring(entry.debugName or entry.id or "?"))
        )
    end
    local factorColumnWidth = math.min(ctx.width * 0.52, 0.30)
    local nameSlotWidth = math.min(maxNameWidth, factorColumnWidth * 0.55)
    local valueOffset = 0.004 + nameSlotWidth + getTextWidth(textSize, "  ")
    local barOffset = valueOffset + getTextWidth(textSize, "100.0%") + 0.008
    local barWidth = math.max(math.min(0.055, factorColumnWidth - barOffset), 0.030)
    local barHeight = lineHeight * 0.25

    for _, entry in ipairs(block.entries) do
        local rowY = y
        local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
        if ctx.registerButton ~= nil then
            ctx.registerButton(
                "implementFactor:" .. entry.selectionKey,
                ctx.x,
                rowY - lineHeight * 0.82,
                ctx.width,
                lineHeight * 0.92,
                "implementFactor",
                entry.selectionKey
            )
        end
        if entry.isSelected then
            ctx.queueRectangle(
                ctx.x,
                rowY - lineHeight * 0.82,
                ctx.width,
                lineHeight * 0.92,
                {0.24, 0.55, 0.90, 0.16}
            )
        end

        drawSectionFittedText(
            ctx,
            ctx.x + 0.002,
            rowY,
            textSize,
            nameSlotWidth,
            tostring(entry.debugName or entry.id or "?"),
            entry.color,
            false
        )
        ctx.queueText(
            ctx.x + valueOffset,
            rowY,
            textSize,
            string.format("%.1f%%", intensity * 100),
            entry.color,
            false
        )

        local barX = ctx.x + barOffset
        local barY = rowY - lineHeight * 0.56
        ctx.queueRectangle(barX, barY, barWidth, barHeight, {0.13, 0.14, 0.17, 0.95})
        if intensity > 0.0001 then
            ctx.queueRectangle(barX, barY, barWidth * intensity, barHeight, entry.color)
        end

        y = y - lineHeight
    end

    y = y - lineHeight * 0.15
    local detailText = "Click an implement factor to show its detailed formula"
    local detailColor = {0.46, 0.49, 0.54, 0.82}
    if block.selectedEntry ~= nil then
        local selected = block.selectedEntry
        local formatText = selected.isPeakHold == true
            and "%s | %s | inputs: %s | result: %.1f%% (peak)"
            or "%s | %s | inputs: %s | result: %.1f%%"
        detailText = string.format(
            formatText,
            tostring(selected.debugName or selected.id or "?"),
            tostring(selected.formula or ""),
            tostring(selected.diagnostic or ""),
            math.clamp(tonumber(selected.intensity) or 0, 0, 1) * 100
        )
        detailColor = selected.color or {0.82, 0.90, 1.0, 1}
    end
    drawSectionFittedText(ctx, ctx.x + 0.002, y, textSize, ctx.width - 0.004, detailText, detailColor, false)
end

local function getImplementResourceColor(resource)
    local r = math.clamp(tonumber(resource) or 1, 0, 1)
    if r >= 0.75 then
        return {0.42, 0.88, 0.52, 1}
    elseif r >= 0.45 then
        return {0.96, 0.84, 0.32, 1}
    elseif r >= 0.20 then
        return {0.98, 0.58, 0.22, 1}
    end
    return {0.98, 0.28, 0.24, 1}
end

local function buildImplementComponentsView(implements, selectedKey)
    if ADS_Components == nil or ADS_Components.ORDERED_COMPONENTS == nil then
        return {blocks = {}, byVehicle = {}, lineCount = 0}
    end

    local blocks = {}
    local byVehicle = {}
    local lineCount = 0
    for _, implement in ipairs(implements) do
        local implObj, implSpec = implement.vehicle, implement.spec
        if type(implSpec.components) == "table" then
            local caps = implSpec.implementCapabilities or {}
            local implKey = implement.key
            local entries = {}
            local selectedEntry = nil
            -- Loader parts share definitions with motorized equipment but live on the implement.
            for _, componentDefinition in ipairs(ADS_Components.ORDERED_COMPONENTS) do
                local componentState = implSpec.components[componentDefinition.id]
                if componentState ~= nil then
                    local assemblyDefinition = ADS_Components.ASSEMBLIES_BY_ID[componentDefinition.assemblyId]
                    local componentDebug = implSpec.componentDebug ~= nil
                        and implSpec.componentDebug[componentDefinition.id]
                        or nil
                    local lossPerHour = math.max(
                        tonumber(componentDebug ~= nil and componentDebug.resourceLossPerHour) or 0,
                        0
                    )
                    local rateRatio = math.max(
                        tonumber(componentDebug ~= nil and componentDebug.resourceLossRateRatio)
                            or (lossPerHour > 0 and 1 or 0),
                        0
                    )
                    local selectionKey = implKey .. ":" .. tostring(componentDefinition.id)
                    local isSelected = selectionKey == selectedKey
                    local modeLabel = "off"
                    if componentDebug ~= nil then
                        if componentDebug.isActive == true then
                            modeLabel = "act"
                        elseif componentDebug.isIdle == true then
                            modeLabel = "idl"
                        elseif componentDebug.isPassive == true then
                            modeLabel = "pas"
                        end
                    end
                    local item = {
                        id = componentDefinition.id,
                        name = getComponentDebugName(componentDefinition),
                        assemblyName = getComponentDebugName(assemblyDefinition),
                        definition = componentDefinition,
                        state = componentState,
                        debug = componentDebug or {},
                        resource = math.clamp(tonumber(componentState.resource) or 0, 0, 1),
                        stress = math.max(tonumber(componentState.stress) or 0, 0),
                        totalStress = math.max(tonumber(componentState.totalStress) or 0, 0),
                        resourceLossPerHour = lossPerHour,
                        resourceLossRateRatio = rateRatio,
                        modeLabel = modeLabel,
                        selectionKey = selectionKey,
                        isSelected = isSelected
                    }
                    if isSelected then
                        selectedEntry = item
                    end
                    table.insert(entries, item)
                end
            end

            if #entries > 0 then
                local summaryLine = string.format(
                    "cond=%.1f%% | prof=%s | rel=%.2f | caps: bear=%d gear=%d hc=%d hl=%d trl=%d",
                    math.clamp(tonumber(implSpec.conditionLevel) or 1, 0, 1) * 100,
                    getImplementProfileLabel(caps),
                    tonumber(implSpec.reliability) or 1,
                    caps.hasRotatingSoilBearings == true and 1 or 0,
                    caps.hasTransportChassis == true and 1 or 0,
                    caps.hasHydraulicCylinders == true and 1 or 0,
                    caps.hasHydraulicLines == true and 1 or 0,
                    caps.isTrailed == true and 1 or 0
                )
                local bodyLineCount = 3.0 + #entries
                local block = {
                    vehicle = implObj,
                    implKey = implKey,
                    implName = implement.name,
                    conditionLevel = math.clamp(tonumber(implSpec.conditionLevel) or 1, 0, 1),
                    bodyLineCount = bodyLineCount,
                    summaryLine = summaryLine,
                    entries = entries,
                    selectedEntry = selectedEntry
                }
                table.insert(blocks, block)
                byVehicle[implObj] = block
                lineCount = lineCount + bodyLineCount
            end
        end
    end

    return {
        blocks = blocks,
        byVehicle = byVehicle,
        lineCount = lineCount
    }
end

local function drawImplementComponentsBlock(ctx, block)
    if block == nil then
        return
    end

    local y = ctx.topY
    local lineHeight = ctx.lineHeight
    local textSize = ctx.textSize

    ctx.queueRectangle(
        ctx.x,
        y - lineHeight * 0.15,
        ctx.width,
        math.max(lineHeight * 0.08, 0.0006),
        {0.34, 0.37, 0.42, 0.90}
    )
    y = y - lineHeight * 0.45

    drawSectionFittedText(ctx, ctx.x, y, textSize, ctx.width, block.summaryLine, {0.82, 0.90, 0.86, 1}, false)
    y = y - lineHeight

    local maxNameWidth = 0
    for _, entry in ipairs(block.entries) do
        maxNameWidth = math.max(
            maxNameWidth,
            getTextWidth(textSize, tostring(entry.name or entry.id or "?"))
        )
    end
    local colWidth = math.min(ctx.width * 0.62, 0.36)
    local nameSlotWidth = math.min(maxNameWidth, colWidth * 0.46)
    local valueOffset = 0.004 + nameSlotWidth + getTextWidth(textSize, "  ")
    local barOffset = valueOffset + getTextWidth(textSize, "100.0%") + 0.008
    local barWidth = math.max(math.min(0.055, colWidth - barOffset), 0.030)
    local metaOffset = barOffset + barWidth + 0.008
    local barHeight = lineHeight * 0.25

    for _, entry in ipairs(block.entries) do
        local rowY = y
        if ctx.registerButton ~= nil then
            ctx.registerButton(
                "implementComponent:" .. entry.selectionKey,
                ctx.x,
                rowY - lineHeight * 0.82,
                ctx.width,
                lineHeight * 0.92,
                "implementComponent",
                entry.selectionKey
            )
        end
        if entry.isSelected then
            ctx.queueRectangle(
                ctx.x,
                rowY - lineHeight * 0.82,
                ctx.width,
                lineHeight * 0.92,
                {0.24, 0.55, 0.90, 0.16}
            )
        end

        local resColor = getImplementResourceColor(entry.resource)
        local rateColor = getWearColor(entry.resourceLossRateRatio, entry.resourceLossPerHour)

        drawSectionFittedText(
            ctx,
            ctx.x + 0.002,
            rowY,
            textSize,
            nameSlotWidth,
            tostring(entry.name or entry.id or "?"),
            {0.92, 0.95, 0.98, 1},
            false
        )
        ctx.queueText(
            ctx.x + valueOffset,
            rowY,
            textSize,
            string.format("%.1f%%", entry.resource * 100),
            resColor,
            false
        )

        local barX = ctx.x + barOffset
        local barY = rowY - lineHeight * 0.56
        ctx.queueRectangle(barX, barY, barWidth, barHeight, {0.13, 0.14, 0.17, 0.95})
        if entry.resource > 0.0001 then
            ctx.queueRectangle(barX, barY, barWidth * entry.resource, barHeight, resColor)
        end

        local metaText = string.format(
            "[%s] x%.2f | loss=%.2f%%/h | str=%.1f%%",
            tostring(entry.modeLabel or "off"),
            entry.resourceLossRateRatio,
            entry.resourceLossPerHour * 100,
            entry.stress * 100
        )
        drawSectionFittedText(
            ctx,
            ctx.x + metaOffset,
            rowY,
            textSize,
            math.max(ctx.width - metaOffset - 0.002, 0.08),
            metaText,
            rateColor,
            false
        )

        y = y - lineHeight
    end

    y = y - lineHeight * 0.15
    local detailText = "Click an implement component to inspect factors and stress"
    local detailColor = {0.46, 0.49, 0.54, 0.82}
    if block.selectedEntry ~= nil then
        local selected = block.selectedEntry
        local def = selected.definition or {}
        local factorParts = getComponentFactorParts(block.vehicle, selected)
        local factorSummary = #factorParts > 0 and table.concat(factorParts, ", ") or "none"
        local baseLifespan = ADS_Config ~= nil and ADS_Config.COMPONENTS ~= nil
            and tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN)
            or 100
        local nomHours = (tonumber(def.nominalLife) or 1) * baseLifespan
        detailText = string.format(
            "%s | life=%.0fh | act=%s idle=%s pass=%.2f | fac: %s",
            tostring(selected.name or selected.id),
            nomHours,
            tostring(def.activityMode),
            tostring(def.idleMode),
            tonumber(def.passiveWear) or 0,
            factorSummary
        )
        detailColor = {0.82, 0.90, 1.0, 1}
    end
    drawSectionFittedText(ctx, ctx.x + 0.002, y, textSize, ctx.width - 0.004, detailText, detailColor, false)
end

function M.drawActiveVehicleHUD(self)
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle:getMotor()
    if motor == nil then
        return
    end

    local cache = self.activeVehicleDebugCache
    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
    if cache.vehicle == vehicle and cache.commands ~= nil and (now - (cache.lastUpdateTime or 0)) < (cache.refreshIntervalMs or 100) then
        M.renderActiveVehicleDebugCache(self, cache)
        return
    end

    local panel = self.activeVehicleDebugPanel
    local textSettings = self.text
    local fontStep = 0.0
    local activeFontSize = (textSettings.normalSize + fontStep) * 0.82
    local activeHeaderSize = activeFontSize * 2.0
    local sectionHeaderSize = activeFontSize + 0.0014
    local activeNormalSize = activeFontSize
    local activeLineHeight = panel.lineHeight + fontStep
    local sectionGap = activeLineHeight
    local contentWidth = panel.width - panel.padding * 2
    local subIndent = 0.006
    local subExpandedGapLines = 0.35
    local subExpandedGap = activeLineHeight * subExpandedGapLines
    local textStartX = panel.x + panel.padding

    local queuedCommands = {}
    local queuedRectangles = {}
    local registeredButtons = {}
    local sectionStates = M.getSectionStates(self)

    local function isSectionExpanded(groupId)
        return groupId ~= nil and sectionStates[groupId] == true
    end

    local function getToggleMarker(groupId)
        if groupId == nil then
            return ""
        end
        return sectionStates[groupId] == true and "[-] " or "[+] "
    end

    local function isSubSectionExpanded(subId, defaultExpanded)
        if subId == nil then
            return false
        end
        local stateValue = sectionStates[subId]
        if stateValue == nil then
            return defaultExpanded == true
        end
        return stateValue == true
    end

    local function getSubToggleMarker(subId, defaultExpanded)
        if subId == nil then
            return ""
        end
        return isSubSectionExpanded(subId, defaultExpanded) and "[-] " or "[+] "
    end

    local function registerButton(groupId, x, y, width, height, kind, targetId, defaultExpanded)
        if groupId == nil then
            return
        end

        table.insert(registeredButtons, {
            id = groupId,
            x = x,
            y = y,
            width = width,
            height = height,
            kind = kind or "section",
            defaultExpanded = defaultExpanded == true,
            factorId = kind == "factor" and targetId or nil,
            componentId = kind == "component" and targetId or nil,
            consumableId = kind == "consumable" and targetId or nil,
            temperatureId = kind == "temperature" and targetId or nil,
            implementFactorKey = kind == "implementFactor" and targetId or nil,
            implementComponentKey = kind == "implementComponent" and targetId or nil
        })
    end

    local function queueText(x, y, size, text, color, isBold)
        table.insert(queuedCommands, {
            x = x,
            y = y,
            size = size,
            text = text,
            color = color or {1, 1, 1, 1},
            bold = isBold == true
        })
    end

    local function queueRectangle(x, y, width, height, color)
        table.insert(queuedRectangles, {
            x = x,
            y = y,
            width = width,
            height = height,
            color = color or {1, 1, 1, 1}
        })
    end

    local function drawSubHeader(subId, title, defaultExpanded, isHead, xPos, yPos, width)
        queueRectangle(
            xPos,
            yPos - activeLineHeight * 0.92,
            width,
            activeLineHeight * 0.98,
            isHead and {0.14, 0.20, 0.28, 0.45} or {0.12, 0.16, 0.22, 0.38}
        )
        registerButton(
            subId,
            xPos,
            yPos - activeLineHeight * 0.95,
            width,
            activeLineHeight * 1.05,
            "subsection",
            nil,
            defaultExpanded
        )
        local text = getSubToggleMarker(subId, defaultExpanded) .. tostring(title or "")
        local size = activeNormalSize * 1.02
        local maxWidth = math.max(width - 0.006, 0.05)
        local measuredWidth = getTextWidth(size, text)
        if measuredWidth > maxWidth and measuredWidth > 0 then
            size = size * maxWidth / measuredWidth
        end
        queueText(
            xPos + 0.003,
            yPos,
            size,
            text,
            isHead and {0.86, 0.93, 1.0, 1} or {0.78, 0.90, 0.96, 1},
            true
        )
        return yPos - activeLineHeight
    end

    local attachedImplements = collectSupportedImplements(spec.implementObjects, vehicle.isServer == true)
    local headVehicleName = (vehicle.getFullName ~= nil and vehicle:getFullName())
        or (vehicle.getName ~= nil and vehicle:getName())
        or "Vehicle"

    local function addLine(target, text, color, style)
        table.insert(target, {
            text = text,
            color = color or {1, 1, 1, 1},
            sizeScale = 1.0
        })
    end

    local function capabilityFlag(value)
        return value == true and "1" or "0"
    end

    local function getImplementModeColor(snapshot)
        if snapshot == nil or snapshot.isExcluded == true then
            return {0.58, 0.58, 0.62, 1}
        end
        local modes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.OPERATING_MODES or nil
        local mode = snapshot.operatingMode
        if mode == (modes ~= nil and modes.WORK_CONTACT or "WORK_CONTACT") then
            return {0.42, 0.92, 0.55, 1}
        elseif mode == (modes ~= nil and modes.HYDRAULIC_MOTION or "HYDRAULIC_MOTION") then
            return {0.38, 0.86, 0.96, 1}
        elseif mode == (modes ~= nil and modes.TRANSPORT or "TRANSPORT") then
            return {0.96, 0.78, 0.36, 1}
        end
        return {0.72, 0.76, 0.82, 1}
    end

    local function appendImplementAdsLines(target, implVehicle, prefix)
        if AdvancedDamageSystemImplement == nil or AdvancedDamageSystemImplement.getDebugSnapshot == nil then
            return
        end
        local snapshot = AdvancedDamageSystemImplement.getDebugSnapshot(implVehicle)
        if snapshot == nil then
            return
        end

        local caps = snapshot.capabilities or {}
        local linePrefix = prefix or "  ADS "
        local simLabel = tostring(snapshot.simulationStatus)
        local remainingMs = tonumber(snapshot.simulationRemainingMs) or 0
        if snapshot.simulationStatus == "waiting" and remainingMs > 0 then
            simLabel = string.format("waiting(%ds)", math.ceil(remainingMs / 1000))
        end
        addLine(target, string.format(
            "%smode=%s | wear=%s | prof=%s | cond=%.1f%% rel=%.2f | sim=%s | spd=%.1f km/h | draft=%.1f/%.1fkN | excl=%s",
            linePrefix,
            tostring(snapshot.operatingMode),
            tostring(snapshot.componentWearMode),
            getImplementProfileLabel(caps),
            (tonumber(snapshot.conditionLevel) or 1) * 100,
            tonumber(snapshot.reliability) or 1,
            simLabel,
            tonumber(snapshot.speedKmh) or 0,
            tonumber(snapshot.rawDraftForce) or tonumber(snapshot.effectiveDraftForce) or 0,
            tonumber(snapshot.maxForce) or 0,
            capabilityFlag(snapshot.isExcluded)
        ), getImplementModeColor(snapshot), 0.90)

        local workSrc = snapshot.workContactSource ~= nil and ("(" .. tostring(snapshot.workContactSource) .. ")") or ""
        local hydSrc = snapshot.hydraulicMotionSource ~= nil and ("(" .. tostring(snapshot.hydraulicMotionSource) .. ")") or ""
        addLine(target, string.format(
            "%ssig: att=%s low=%s mov=%s wrkA=%s wrkC=%s%s soil=%s hyd=%s%s | cap: wa=%s fld=%s whl=%s pto=%s hl=%s hc=%s trl=%s",
            linePrefix,
            capabilityFlag(snapshot.isAttached),
            capabilityFlag(snapshot.isLowered),
            capabilityFlag(snapshot.isMoving),
            capabilityFlag(snapshot.workAreaActive),
            capabilityFlag(snapshot.hasWorkContact),
            workSrc,
            capabilityFlag(snapshot.isOnFieldSoil),
            capabilityFlag(snapshot.hasHydraulicMotion),
            hydSrc,
            capabilityFlag(caps.hasWorkAreas),
            capabilityFlag(caps.hasFoldable),
            capabilityFlag(caps.hasOwnWheels),
            capabilityFlag(caps.hasPtoInput),
            capabilityFlag(caps.hasHydraulicLines),
            capabilityFlag(caps.hasHydraulicCylinders),
            capabilityFlag(caps.isTrailed)
        ), {0.76, 0.84, 0.94, 1}, 0.88)

        local activeFactors = {}
        for _, entry in ipairs(snapshot.factors or {}) do
            local intensity = tonumber(entry.intensity) or 0
            if intensity > 0.0001 then
                local abbr = tostring(entry.abbreviation or entry.id or "?")
                table.insert(activeFactors, string.format("%s=%.0f%%", abbr, intensity * 100))
            end
        end
        local factorSummary = #activeFactors > 0 and table.concat(activeFactors, ", ") or "none"

        addLine(target, string.format(
            "%sctx: lim=%.0f r=%.2f | F=%.1f/%.1f | d=%s | soil=%s wet=%.2f stn=%d(m=%s) | yaw=%.1f curv=%.1f(%s) | pto=%s | fac=%s",
            linePrefix,
            tonumber(snapshot.rawSpeedLimitKmh) or 0,
            tonumber(snapshot.speedRatio) or 0,
            tonumber(snapshot.effectiveDraftForce) or 0,
            tonumber(snapshot.maxForce) or 0,
            tostring(snapshot.tillageDepthMode or "none"),
            tostring(snapshot.groundTypeName or "NONE"),
            tonumber(snapshot.groundWetness) or 0,
            tonumber(snapshot.stoneLevel) or 0,
            capabilityFlag(snapshot.stoneMask),
            tonumber(snapshot.yawRateDegPerSec) or 0,
            tonumber(snapshot.turnCurvatureDegPerM) or 0,
            tostring(snapshot.turnDirectionRelation or "sym"),
            capabilityFlag(snapshot.isPtoActive),
            factorSummary
        ), {0.82, 0.90, 0.86, 1}, 0.88)

        local implSpec = implVehicle ~= nil and implVehicle.spec_AdvancedDamageSystemImplement or nil
        local fastenersState = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
            and ADS_Consumables.getConsumableState(implVehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY) or nil
        if fastenersState ~= nil then
            local fastenersDbg = (implSpec.debugData or {}).implementFasteners or {}
            local intervalHours = ADS_Config ~= nil and ADS_Config.getConsumablesWearIntervalHours ~= nil
                and math.max(tonumber(ADS_Config.getConsumablesWearIntervalHours()) or 5, 0.0001) or 5
            local fastenersLossPerHourPct = math.max(tonumber(fastenersDbg.levelToReducePerInterval) or 0, 0) / intervalHours * 100
            addLine(target, string.format(
                "%sfasteners: lvl=%.1f%% (-%.2f%%/h) | base=%.2f | m=x%.2f (%s)",
                linePrefix,
                (tonumber(fastenersState.level) or 1) * 100,
                fastenersLossPerHourPct,
                tonumber(fastenersDbg.baseRate) or 0,
                tonumber(fastenersDbg.totalMultiplier) or 0,
                tostring(fastenersDbg.mode or "idle")
            ), {0.92, 0.82, 0.55, 1}, 0.88)
        end
    end

    local function listToString(list)
        if list == nil or #list == 0 then
            return "-"
        end

        return table.concat(list, ",")
    end

    local stateRowSize = activeNormalSize * 0.95
    local stateRowGap = getTextWidth(stateRowSize, "  ")
    local stateBarWidth = 0.05

    local runtimeStateIds = {}
    for _, stateEntry in ipairs((ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.RUNTIME_STATE_DEFINITIONS) or {}) do
        runtimeStateIds[stateEntry.id] = true
    end

    local headStates = collectMachineStates(spec, runtimeStateIds)
    local headEffects = collectMachineEffects(vehicle)

    local machineStatesList = {
        {
            subId = "states:vehicle",
            defaultExpanded = true,
            isHead = true,
            title = string.format(
                "%s (Vehicle | breakdowns=%d, states=%d)",
                headVehicleName,
                #headStates.breakdownRows,
                #headStates.stateRows
            ),
            states = headStates
        }
    }
    local machineEffectsList = {
        {
            subId = "effects:vehicle",
            defaultExpanded = true,
            isHead = true,
            title = string.format(
                "%s (Vehicle | effects=%d)",
                headVehicleName,
                #headEffects.effectEntries
            ),
            effects = headEffects
        }
    }

    local stateLabelWidth = 0
    for _, row in ipairs(headStates.breakdownRows) do
        stateLabelWidth = math.max(stateLabelWidth, getTextWidth(stateRowSize, row.label))
    end
    for _, row in ipairs(headStates.stateRows) do
        stateLabelWidth = math.max(stateLabelWidth, getTextWidth(stateRowSize, row.label))
    end

    for _, desc in ipairs(attachedImplements.withComponents) do
        local loader = getImplementProfileLabel(desc.spec.implementCapabilities) == "frontLoader" and desc.vehicle or nil
        local implStates = collectMachineStates(desc.spec, runtimeStateIds, loader)
        local implEffects = collectMachineEffects(desc.vehicle)
        for _, row in ipairs(implStates.breakdownRows) do
            stateLabelWidth = math.max(stateLabelWidth, getTextWidth(stateRowSize, row.label))
        end
        for _, row in ipairs(implStates.stateRows) do
            stateLabelWidth = math.max(stateLabelWidth, getTextWidth(stateRowSize, row.label))
        end
        table.insert(machineStatesList, {
            subId = "states:impl:" .. desc.key,
            defaultExpanded = false,
            isHead = false,
            title = string.format(
                "%s (Implement | breakdowns=%d, states=%d)",
                desc.name,
                #implStates.breakdownRows,
                #implStates.stateRows
            ),
            states = implStates
        })
        table.insert(machineEffectsList, {
            subId = "effects:impl:" .. desc.key,
            defaultExpanded = false,
            isHead = false,
            title = string.format(
                "%s (Implement | effects=%d)",
                desc.name,
                #implEffects.effectEntries
            ),
            effects = implEffects
        })
    end

    local stateRowLayout = {
        barX = stateLabelWidth + stateRowGap,
        barWidth = stateBarWidth
    }
    stateRowLayout.valueX = stateRowLayout.barX + stateBarWidth + stateRowGap
    stateRowLayout.rateX = stateRowLayout.valueX + getTextWidth(stateRowSize, "100.0%") + stateRowGap
    stateRowLayout.paramsX = stateRowLayout.rateX + getTextWidth(stateRowSize, "+999.9%/h") + stateRowGap

    local statesTotalLineCount = 0
    for _, machineEntry in ipairs(machineStatesList) do
        statesTotalLineCount = statesTotalLineCount + 1
        if isSubSectionExpanded(machineEntry.subId, machineEntry.defaultExpanded) then
            local machineStates = machineEntry.states
            local contentLines = 0
            if #machineStates.breakdownRows > 0 then
                contentLines = contentLines + #machineStates.breakdownLines
            end
            if #machineStates.stateRows > 0 then
                contentLines = contentLines + #machineStates.stateLines
            end
            if contentLines == 0 then
                contentLines = 1
            end
            statesTotalLineCount = statesTotalLineCount + contentLines + subExpandedGapLines
        end
    end
    local machineStatesView = {
        machines = machineStatesList,
        lineCount = statesTotalLineCount
    }

    local effectsTotalLineCount = 0
    for _, machineEntry in ipairs(machineEffectsList) do
        effectsTotalLineCount = effectsTotalLineCount + 1
        if isSubSectionExpanded(machineEntry.subId, machineEntry.defaultExpanded) then
            local machineEffects = machineEntry.effects
            local contentLines = #machineEffects.effectLines > 0 and #machineEffects.effectLines or 1
            effectsTotalLineCount = effectsTotalLineCount + contentLines + subExpandedGapLines
        end
    end
    local machineEffectsView = {
        machines = machineEffectsList,
        lineCount = effectsTotalLineCount
    }

    local aiCruiseLines = {}
    if vehicle:getIsAIActive() and spec.debugData and spec.debugData.aiWorker then
        local dbg = spec.debugData.aiWorker
        local pidState = spec.aiWorkerPid or {}
        local cruiseSpeed = vehicle:getCruiseControlSpeed() or 0
        local ccState = vehicle:getCruiseControlState() or 0

        addLine(aiCruiseLines, string.format(
            "cc: %.1f (s:%d) | stress: %.3f (f: %.3f | l/e/t: %.3f/%.3f/%.3f) | e/i/d: %.3f/%.3f/%.3f | red: %.2f | base/tgt/app: %.1f/%.1f/%.1f | t: %.0fms",
            cruiseSpeed,
            ccState,
            dbg.stress or 0,
            dbg.filteredStress or 0,
            dbg.loadStress or 0,
            dbg.engineStress or 0,
            dbg.transStress or 0,
            dbg.error or 0,
            dbg.integral or 0,
            dbg.derivative or 0,
            dbg.reduction or 0,
            dbg.baseCruiseSpeed or 0,
            dbg.targetSpeed or 0,
            dbg.appliedSpeed or 0,
            pidState.applyTimer or 0
        ), {0.75, 1, 0.85, 1}, 0.95)
    end

    local function asPercent(value)
        return (value or 0) * 100
    end

    local overviewLines = {}
    local cloggingLines = {}
    local vehicleCapabilities = spec.adsVehicleCapabilities or {}
    local weatherFactor = tonumber((ADS_Main ~= nil and ADS_Main.currentWeatherFactor) or 1.0) or 1.0
    local lubricationLevel = ADS_Consumables.getLowestSupportedLubricationLevel(vehicle)
    local paintState = math.max(1 - (tonumber(vehicle.getWearTotalAmount ~= nil and vehicle:getWearTotalAmount() or 0) or 0), 0)
    local operatingHours = 0
    local currentOperatingSeconds = 0
    if vehicle.getOperatingTime ~= nil then
        currentOperatingSeconds = math.floor((tonumber(vehicle:getOperatingTime()) or 0) / 1000)
    end
    if vehicle.getFormattedOperatingTime ~= nil then
        operatingHours = tonumber(vehicle:getFormattedOperatingTime()) or 0
    end
    addLine(overviewLines, string.format(
        "op.sec: %ds (real: %ds) | op.h: %.1fh | condition: %.2f%% | rel: %.2f%% | mnt: %.2f%% | wf: %.3f | roof: %s | lube: %.2f%% | paint: %.2f%%",
        currentOperatingSeconds,
        math.floor((tonumber(spec.realOperatingTime) or 0) / 1000),
        operatingHours,
        asPercent(spec.conditionLevel or 0),
        asPercent(spec.reliability or 0),
        asPercent(spec.maintainability or 0),
        weatherFactor,
        tostring(spec.isUnderRoof == true),
        asPercent(lubricationLevel),
        asPercent(paintState)
    ), {1, 1, 1, 1}, 0.95)

    -- Which type ADS takes the machine for and which hydraulic rules follow from it.
    if ADS_Hydraulic ~= nil and ADS_Hydraulic.getRulesSummary ~= nil then
        local typeLine, rulesLine = ADS_Hydraulic.getRulesSummary(vehicle)
        addLine(overviewLines, typeLine, {0.8, 0.9, 1, 1}, 0.95)
        addLine(overviewLines, rulesLine, {0.8, 0.9, 1, 1}, 0.95)
    end

    if isSectionExpanded("overview") then
        local appraisal = ADS_Components.getVehicleAppraisal(vehicle)
        local _, vanillaPrice = ADS_Components.getVanillaSellPriceCondition(vehicle)
        -- Compare both base valuations before the sale-location multiplier.
        addLine(overviewLines, string.format(g_i18n:getText("ads_debug_sale_prices_format"),
            g_i18n:formatMoney(appraisal.price, 0, true),
            g_i18n:formatMoney(vanillaPrice, 0, true)
        ), {1, 1, 1, 1}, 0.95)
    end

    addLine(overviewLines, string.format(
        "Traits/Mechanics: track=%s wheel=%s elec=%s cvt=%s addon=%s | blow=%s lub=%s hyd=%s work=%s pto=%s mass=%s | db:t=%s w=%s b=%s s=%s",
        capabilityFlag(vehicleCapabilities.hasCrawlerTracks),
        capabilityFlag(vehicleCapabilities.hasWheels),
        capabilityFlag(vehicleCapabilities.isElectricVehicle),
        capabilityFlag(vehicleCapabilities.hasCVTTransmission),
        capabilityFlag(vehicleCapabilities.hasCVTAddon),
        capabilityFlag(vehicleCapabilities.requiresBlowOut),
        capabilityFlag(vehicleCapabilities.requiresLubrication),
        capabilityFlag(vehicleCapabilities.hydraulicsEnabled),
        capabilityFlag(vehicleCapabilities.workProcessEnabled),
        capabilityFlag(vehicleCapabilities.ptoSharpAngleWearEnabled),
        capabilityFlag(vehicleCapabilities.usesTruckMassModel),
        capabilityFlag(vehicleCapabilities.trackBreakdowns),
        capabilityFlag(vehicleCapabilities.wheelBearingBreakdowns),
        capabilityFlag(vehicleCapabilities.brakeBreakdowns),
        capabilityFlag(vehicleCapabilities.steeringLinkageBreakdowns)
    ), {0.8, 0.9, 1, 1}, 0.90)

    local factorEntries = ADS_Factors ~= nil and ADS_Factors.getDisplayEntries ~= nil
        and ADS_Factors.getDisplayEntries(vehicle)
        or {}
    local factorColumnDefinitions = {
        {
            groups = {
                {id = "engine", label = "ENGINE"},
                {id = "thermal", label = "THERMAL"},
                {id = "electrical", label = "ELECTRICAL"}
            }
        },
        {
            groups = {
                {id = "drivetrain", label = "DRIVETRAIN"},
                {id = "environment", label = "ENVIRONMENT"}
            }
        },
        {
            groups = {
                {id = "hydraulics", label = "HYDRAULICS"},
                {id = "cooling", label = "COOLING"},
                {id = "workprocess", label = "WORK PROCESS"}
            }
        },
        {
            groups = {
                {id = "chassis", label = "CHASSIS"},
                {id = "fuel", label = "FUEL"}
            }
        }
    }
    local factorsByGroup = {}

    for _, columnDefinition in ipairs(factorColumnDefinitions) do
        for _, groupDefinition in ipairs(columnDefinition.groups) do
            factorsByGroup[groupDefinition.id] = {}
        end
    end

    for _, entry in ipairs(factorEntries) do
        local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
        entry.intensity = intensity
        entry.color = getFactorIntensityColor(intensity)
        factorsByGroup[entry.group] = factorsByGroup[entry.group] or {}
        table.insert(factorsByGroup[entry.group], entry)
    end

    local factorGroupGapLines = 0.45
    local factorContentLineCount = 0
    for _, columnDefinition in ipairs(factorColumnDefinitions) do
        local columnLineCount = 0
        local visibleGroupCount = 0
        for _, groupDefinition in ipairs(columnDefinition.groups) do
            local groupEntries = factorsByGroup[groupDefinition.id] or {}
            if #groupEntries > 0 then
                columnLineCount = columnLineCount + 3 + #groupEntries
                visibleGroupCount = visibleGroupCount + 1
            end
        end
        if visibleGroupCount > 1 then
            columnLineCount = columnLineCount + (visibleGroupCount - 1) * factorGroupGapLines
        end
        columnDefinition.lineCount = columnLineCount
        factorContentLineCount = math.max(factorContentLineCount, columnLineCount)
    end
    local factorGridLineCount = factorContentLineCount
    factorContentLineCount = factorGridLineCount + 1

    local selectedFactorEntry = nil
    for _, entry in ipairs(factorEntries) do
        if entry.id == self.debugSelectedFactorId then
            selectedFactorEntry = entry
            break
        end
    end

    local factorSectionTitle = "FACTORS"

    local componentView = buildComponentDebugView(vehicle, spec, self.debugSelectedComponentId)
    local componentLayout = buildComponentGridLayout(componentView, activeLineHeight)
    local consumableView = buildConsumableDebugView(vehicle, spec)
    local consumableLayout = buildConsumableGridLayout(consumableView, activeLineHeight)
    local temperatureView = buildTemperatureDebugView(vehicle, self.debugSelectedTemperatureId)
    local electricalView = buildElectricalDebugView(vehicle)

    local engineConsumablesDbg = (spec.debugData or {}).engineConsumables or {}
    local transHydConsumablesDbg = (spec.debugData or {}).transmissionHydraulicConsumables or {}
    local fuelFilterDbg = (spec.debugData or {}).fuelFilter or {}
    local coolantDbg = (spec.debugData or {}).coolant or {}
    local batteryConsumableDbg = (spec.debugData or {}).batteryConsumable or {}
    local lubricationPointsDbg = (spec.debugData or {}).lubricationPoints or {}
    local airIntakeDbg = (spec.debugData or {}).airIntake or {}
    local airFilterDbg = (spec.debugData or {}).airFilter or {}
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local engineDeposits = consumables.engineDeposits or {}
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local consumablesProgressPerHour = 1 / maintenanceInterval
    local function perHourPercent(perIntervalValue)
        return math.max(tonumber(perIntervalValue) or 0, 0) * consumablesProgressPerHour * 100
    end

    local fluidCapacities = spec.fluidCapacities or {}
    local function formatCapacityLiters(value)
        local capacity = math.max(tonumber(value) or 0, 0)
        if math.abs(capacity - math.floor(capacity + 0.5)) < 0.001 then
            return string.format("%.0f", capacity)
        end
        return string.format("%.1f", capacity)
    end
    local fluidCapacityLines = {}
    addLine(fluidCapacityLines, string.format(
        "Fluid capacities: Motor oil %s L | Transmission/Hydraulic %s L | Coolant %s L",
        formatCapacityLiters(fluidCapacities.motorOilLiters),
        formatCapacityLiters(fluidCapacities.transmissionHydraulicOilLiters),
        formatCapacityLiters(fluidCapacities.coolantLiters)
    ), {1.0, 0.92, 0.62, 1}, 0.95)

    local engineLubLines = {}
    addLine(engineLubLines, string.format(
        "%.0f%% (base %.0f%% %+.0f%%) | lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | fc: %.1f%% (+%.2f%%/h) | Engine Air Supply: %.1f%% | AI: %.2f%% (+%.2f%%/h) | AF current: %.2f%% (+%.2f%%/h)",
        (tonumber(spec.engineLubricationLevel) or 0) * 100,
        (tonumber(engineConsumablesDbg.engineLubricationBaseLevel) or 0) * 100,
        (tonumber(engineConsumablesDbg.engineLubricationModifier) or 0) * 100,
        (tonumber(motorOil.level) or 0) * 100,
        perHourPercent(engineConsumablesDbg.levelToReducePerInterval),
        (tonumber(motorOil.quality) or 0) * 100,
        perHourPercent(engineConsumablesDbg.qualityToReducePerInterval),
        (tonumber(consumables.oilFilter.clogging) or 0) * 100,
        perHourPercent(engineConsumablesDbg.filterCloggingToAddPerInterval),
        (tonumber(spec.engineAirSupplyLevel) or 0) * 100,
        (tonumber(spec.airIntakeClogging) or 0) * 100,
        perHourPercent(airIntakeDbg.cloggingToAddPerInterval),
        (tonumber(consumables.airFilter.clogging) or 0) * 100,
        perHourPercent(airFilterDbg.cloggingToAddPerInterval)
    ), {0.72, 0.95, 0.72, 1}, 0.95)
    addLine(engineLubLines, string.format(
        "Air filter permanent clogging: %.2f%% (+%.2f%%/h)",
        (tonumber(consumables.airFilter.permanentClogging) or 0) * 100,
        perHourPercent(airFilterDbg.permanentCloggingToAddPerInterval)
    ), {0.72, 0.95, 0.72, 1}, 0.95)
    addLine(engineLubLines, string.format(
        "Engine deposits: %.1f%% | mode: %s | delta: %+.2f%%/min | equivalent idle: %.1f min | oil quality loss: x%.2f",
        (tonumber(engineDeposits.level) or 0) * 100,
        tostring(engineConsumablesDbg.engineDepositMode or "unknown"),
        (tonumber(engineConsumablesDbg.engineDepositDeltaPerSecond) or 0) * 60 * 100,
        (tonumber(engineConsumablesDbg.engineDepositEquivalentSeconds) or 0) / 60,
        tonumber(engineConsumablesDbg.contaminantLoadMultiplier)
            or (1 + (tonumber(engineDeposits.level) or 0)
                * (tonumber(
                    ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
                        .MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_MAXIMUM_INCREASE
                ) or 1.0))
    ), {0.95, 0.76, 0.42, 1}, 0.95)

    local transmissionHydraulicLubLines = {}
    addLine(transmissionHydraulicLubLines, string.format(
        "%.0f%% | lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | fc: %.1f%% (+%.2f%%/h)",
        (tonumber(spec.transmissionHydraulicLubricationLevel) or 0) * 100,
        (tonumber(transmissionHydraulicOil.level) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.levelToReducePerInterval),
        (tonumber(transmissionHydraulicOil.quality) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.qualityToReducePerInterval),
        (tonumber(consumables.transmissionHydraulicOilFilter.clogging) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.filterCloggingToAddPerInterval)
    ), {0.72, 0.90, 1.0, 1}, 0.95)

    local fuelFilterLines = {}
    addLine(fuelFilterLines, string.format(
        "tier: %s (x%.2f) | clg: %.1f%% (+%.2f%%/h) | cons: %.1f%% (fuel dirt x%.2f) | mult: x%.2f",
        tostring(fuelFilterDbg.fuelFilterTier or "ORIGINAL"),
        tonumber(fuelFilterDbg.tierCloggingMultiplier or 1) or 1,
        (tonumber(consumables.fuelFilter.clogging) or 0) * 100,
        perHourPercent(fuelFilterDbg.cloggingToAddPerInterval),
        (tonumber(fuelFilterDbg.currentFuelUsageRatio) or 0) * 100,
        tonumber(fuelFilterDbg.consumptionFactor) or 1,
        tonumber(fuelFilterDbg.totalMultiplier) or 1
    ), {1.0, 0.86, 0.55, 1}, 0.95)

    local coolantLines = {}
    addLine(coolantLines, string.format(
        "tier: %s | lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | boil: %.1fC (q: %.3f, inf: %.3f) | mult: x%.2f",
        tostring(coolant.tier or "ORIGINAL"),
        (tonumber(coolant.level) or 0) * 100,
        perHourPercent(coolantDbg.levelToReducePerInterval),
        (tonumber(coolant.quality) or 0) * 100,
        perHourPercent(coolantDbg.qualityToReducePerInterval),
        tonumber(coolantDbg.engineTemperature) or 0,
        tonumber(coolantDbg.boilCurve) or 0,
        tonumber(coolantDbg.boilInfluence) or 0,
        tonumber(coolantDbg.qualityMultiplier) or 1
    ), {0.55, 0.90, 1.0, 1}, 0.95)

    local batteryConsumableLines = {}
    addLine(batteryConsumableLines, string.format(
        "tier: %s | health: %.1f%% (-%.3f%%/h) | mode: %s | base: %.3f | soc: %.1f%% (q: %.3f, m: %.3f) | temp: %.1fC (q: %.3f, inf: %.3f) | vib r/s: %.3f/%.3f (q: %.3f, field: %.2f, inf: %.3f) | m: %.3f",
        tostring(consumables.battery.tier or "ORIGINAL"),
        (tonumber(consumables.battery.health) or 0) * 100,
        perHourPercent(batteryConsumableDbg.healthToReducePerInterval),
        batteryConsumableDbg.isActive == true and "active" or "passive",
        tonumber(batteryConsumableDbg.baseDegradationRate) or 0,
        (tonumber(batteryConsumableDbg.soc) or 0) * 100,
        tonumber(batteryConsumableDbg.deepDischargeCurve) or 0,
        tonumber(batteryConsumableDbg.deepDischargeMultiplier) or 1,
        tonumber(batteryConsumableDbg.batteryTempC) or 0,
        tonumber(batteryConsumableDbg.overheatCurve) or 0,
        tonumber(batteryConsumableDbg.overheatInfluence) or 0,
        tonumber(batteryConsumableDbg.vibrationRaw) or 0,
        tonumber(batteryConsumableDbg.vibrationSignal) or 0,
        tonumber(batteryConsumableDbg.vibrationCurve) or 0,
        tonumber(batteryConsumableDbg.vibrationFieldMultiplier) or 1,
        tonumber(batteryConsumableDbg.vibrationInfluence) or 0,
        tonumber(batteryConsumableDbg.totalMultiplier) or 1
    ), {0.80, 0.92, 1.0, 1}, 0.95)

    local lubricationPointSections = {}
    local function addLubricationPointSection(title, capabilityKey, levelKey, debugKey, kind)
        if vehicleCapabilities[capabilityKey] ~= true then
            return
        end

        local dbg = lubricationPointsDbg[debugKey] or {}
        local lines = {}
        local envDesc = dbg.isUnderRoof and "roof" or (dbg.isWet and "rain" or "open")
        local actDesc = dbg.mode or (dbg.isActive and "act" or "idle")
        addLine(lines, string.format(
            "lvl: %.1f%% (-%.2f%%/h) | base: %.2f | m: x%.2f (%s, %s)",
            asPercent(consumables[levelKey] and consumables[levelKey].level or 1),
            perHourPercent(dbg.levelToReducePerInterval),
            tonumber(dbg.baseRate) or 0,
            tonumber(dbg.totalMultiplier) or 1,
            envDesc,
            actDesc
        ), {0.92, 0.82, 0.55, 1}, 0.95)
        table.insert(lubricationPointSections, {title = title, lines = lines, group = "consumables"})
    end

    if vehicleCapabilities.harvestProfile and ADS_Consumables.hasSplitHarvestGrease(vehicle) then
        for _, key in ipairs(ADS_Consumables.HARVEST_LUBRICATION_KEYS) do
            local component = ADS_Consumables.getHarvestLubricationComponent(vehicle, key)
            if component then addLubricationPointSection(component .. " Grease", "workUnitLubricationEnabled", key, key, "work") end
        end
    else
        addLubricationPointSection("Work Unit Grease", "workUnitLubricationEnabled", "workUnitLubrication", "workUnit", "work")
    end
    addLubricationPointSection("Chassis Grease", "frontAxleSteeringLubricationEnabled", "chassisLubrication", "chassis", "chassis")
    addLubricationPointSection("Loader Grease", "loaderEquipmentLubricationEnabled", "loaderLubrication", "loader", "exposed")
    addLubricationPointSection("Rear Hitch Grease", "hitchLubricationEnabled", "hitchLubrication", "hitch", "exposed")
    addLubricationPointSection("PTO Driveshaft Grease", "ptoLubricationEnabled", "ptoLubrication", "pto", "exposed")

    local drivetrainView = isSectionExpanded("drivetrain")
        and buildDrivetrainDebugView(vehicle) or {rows = {}, lineCount = 0}
    -- Machines without hydraulic components have no hydraulics section at all.
    local hasHydraulics = ADS_Components.getSystemComponentCount(vehicle, "hydraulics") > 0
    local hydraulicsView = hasHydraulics and isSectionExpanded("hydraulics")
        and buildHydraulicsDebugView(vehicle) or {rows = {}, lineCount = 0}

    local serviceDataLines = {}
    local states = AdvancedDamageSystem.STATUS
    local isUnderService = spec.currentState ~= states.READY
    if isUnderService then
        local pendingInspectionQueue = spec.pendingInspectionQueue or {}
        local pendingRepairQueue = spec.pendingRepairQueue or {}
        local pendingSelectedBreakdowns = spec.pendingSelectedBreakdowns or {}
        local progressPercent = 0
        if (spec.pendingProgressTotalTime or 0) > 0 then
            local progressRatio = math.min(math.max((spec.pendingProgressElapsedTime or 0) / spec.pendingProgressTotalTime, 0), 1)
            progressPercent = math.floor(progressRatio * 100)
        end

        addLine(serviceDataLines, string.format(
            "cur/pl/ws: %s/%s/%s | o1/o2/o3/price: %s/%s/%s/%s",
            localizeDebugValue(spec.currentState),
            localizeDebugValue(spec.plannedState),
            localizeDebugValue(spec.workshopType),
            localizeDebugValue(spec.serviceOptionOne),
            localizeDebugValue(spec.serviceOptionTwo),
            localizeDebugValue(spec.serviceOptionThree),
            tostring(spec.pendingServicePrice)
        ), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, string.format(
            "tm/el/tt(ms): %.0f/%.0f/%.0f | prg: %d%% | step: %d | q(sel/insp/rep): %d/%d/%d",
            spec.maintenanceTimer or 0,
            spec.pendingProgressElapsedTime or 0,
            spec.pendingProgressTotalTime or 0,
            progressPercent,
            spec.pendingProgressStepIndex or 0,
            #pendingSelectedBreakdowns,
            #pendingInspectionQueue,
            #pendingRepairQueue
        ), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, string.format(
            "cur condition: %.4f",
            spec.conditionLevel or 0
        ), {1, 0.95, 0.75, 1}, 0.95)

        addLine(serviceDataLines, "sel: " .. listToString(pendingSelectedBreakdowns), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, "insp: " .. listToString(pendingInspectionQueue), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, "rep: " .. listToString(pendingRepairQueue), {1, 0.95, 0.75, 1}, 0.95)
    end

    local overviewSection = {title = "Overall", lines = overviewLines}
    local cloggingSourcesView = isSectionExpanded("clogging") and buildCloggingSourcesView(vehicle, spec)
        or {rows = {}, lineCount = 0}
    local cloggingSection = {title = "Clogging", lines = cloggingLines, cloggingSourcesView = cloggingSourcesView,
        lineCount = #cloggingLines + cloggingSourcesView.lineCount}
    local sections = {}
    local implementLines = {}
    local harvestProfile = vehicleCapabilities.harvestProfile
    if harvestProfile ~= nil then
        addLine(implementLines, string.format("Harvest: %s (%s) | process: %s | unload: %s | integratedHeader: %s",
            harvestProfile.id, harvestProfile.source, harvestProfile.processing,
            harvestProfile.unloading, tostring(harvestProfile.hasIntegratedHeader)), {1, 1, 1, 1}, 0.95)
        addLine(implementLines, string.format("Harvest hopper: finite: %s | direct discharge: %s",
            tostring(harvestProfile.hasFiniteHopper == true), tostring(harvestProfile.isDirectDischarge == true)),
            {1, 1, 1, 1}, 0.95)
        local harvestState = spec.harvestState or {}
        local activity = vehicle.isServer and string.format("drive: %s | cropInput: %s | unloadActive: %s | unloading: %s",
            tostring(harvestState.isDriveActive == true), tostring(harvestState.isProcessing == true),
            tostring(harvestState.isUnloadingActive == true),
            tostring(harvestState.isUnloading == true)) or "activity cache: server only"
        addLine(implementLines, "Harvest " .. activity, {1, 1, 1, 1}, 0.95)
    end
    addLine(implementLines, string.format(
        "Implements: lowered: %s | operating: %s | lifted: %s | operatingMass: %.1f | liftedMass: %.1f | connectedPto: %s | ptoActive: %s | harvesting: %s",
        tostring(spec.isImplementLowered == true),
        tostring(spec.isImplementOperating == true),
        tostring(spec.isImplementLifted == true),
        tonumber(spec.operatingMass or 0) or 0,
        tonumber(spec.liftedMass or 0) or 0,
        tostring(spec.hasConnectedPto == true),
        tostring(spec.isPtoActive == true),
        tostring(spec.isHarvesting == true)
    ), {1, 1, 1, 1}, 0.95)

    for index, impl in ipairs(spec.implements or {}) do
        addLine(implementLines, string.format(
            "#%d %s | mass: %.1f | jointType: %s | lowered: %s | supportWheels: %d | moving: %s | foldMoving: %s | plowRotating: %s | cylinderMoving: %s | head: %s",
            index,
            tostring(impl.name or "implement"),
            tonumber(impl.mass or 0) or 0,
            tostring(impl.jointTypeId),
            tostring(impl.isLowered == true),
            tonumber(impl.supportWheelCount or 0) or 0,
            tostring(impl.isMoving == true),
            tostring(impl.isFoldMoving == true),
            tostring(impl.isPlowRotationMoving == true),
            tostring(impl.isCylinderedMoving == true),
            tostring(impl.isHead == true)
        ), {0.92, 0.96, 1.0, 1}, 0.90)

        if vehicle.isServer == true then
            local implObj = spec.implementObjects ~= nil and spec.implementObjects[index] or nil
            if implObj ~= nil and implObj.spec_AdvancedDamageSystemImplement ~= nil then
                appendImplementAdsLines(implementLines, implObj, "  ADS ")
            end
        end
    end

    if vehicle.isServer ~= true then
        addLine(implementLines, "ADS Implements: server only (host)", {0.75, 0.78, 0.85, 1}, 0.90)
    elseif isSectionExpanded("implements") and ADS_Main ~= nil and ADS_Main.vehicles ~= nil
        and vehicle.rootNode ~= nil and getWorldTranslation ~= nil then
        local implementCfg = ADS_Config ~= nil and ADS_Config.IMPLEMENT or nil
        local rangeM = math.max(tonumber(implementCfg ~= nil and implementCfg.DEBUG_DETACHED_RANGE_M or nil) or 25, 0)
        local maxCount = math.max(tonumber(implementCfg ~= nil and implementCfg.DEBUG_DETACHED_MAX_COUNT or nil) or 3, 0)
        local vx, vy, vz = getWorldTranslation(vehicle.rootNode)
        local detachedNearby = {}

        for _, candidate in pairs(ADS_Main.vehicles) do
            if candidate ~= nil and candidate ~= vehicle
                and candidate.spec_AdvancedDamageSystemImplement ~= nil
                and candidate.rootNode ~= nil then
                local candidateSpec = candidate.spec_AdvancedDamageSystemImplement
                local isCandidateAttached = candidateSpec.hitchContext ~= nil
                    and candidateSpec.hitchContext.isAttached == true
                if not isCandidateAttached then
                    local cx, cy, cz = getWorldTranslation(candidate.rootNode)
                    local dx, dy, dz = cx - vx, cy - vy, cz - vz
                    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
                    if distance <= rangeM then
                        table.insert(detachedNearby, {
                            vehicle = candidate,
                            distance = distance
                        })
                    end
                end
            end
        end

        if #detachedNearby > 0 and maxCount > 0 then
            table.sort(detachedNearby, function(a, b)
                if a.distance ~= b.distance then
                    return a.distance < b.distance
                end
                return tostring(a.vehicle.uniqueId or "") < tostring(b.vehicle.uniqueId or "")
            end)

            addLine(implementLines, string.format("Nearby detached ADS implements (<%.0fm):", rangeM),
                {0.85, 0.90, 1.0, 1}, 0.92)
            local limit = math.min(#detachedNearby, maxCount)
            for i = 1, limit do
                local entry = detachedNearby[i]
                local implVehicle = entry.vehicle
                local implName = (implVehicle.getFullName ~= nil and implVehicle:getFullName())
                    or (implVehicle.getName ~= nil and implVehicle:getName())
                    or tostring(implVehicle.uniqueId or "implement")
                addLine(implementLines, string.format("#D%d %s (%.1fm)", i, tostring(implName), entry.distance),
                    {0.92, 0.96, 1.0, 1}, 0.90)
                appendImplementAdsLines(implementLines, implVehicle, "  ADS ")
            end
        end
    end

    local implementFactorsView = (vehicle.isServer == true and isSectionExpanded("factors") and #attachedImplements.supported > 0)
        and buildImplementFactorsView(spec.implementObjects, self.debugSelectedImplementFactorKey)
        or {blocks = {}, byVehicle = {}, lineCount = 0}
    local implementComponentsView = (isSectionExpanded("components") and #attachedImplements.withComponents > 0)
        and buildImplementComponentsView(attachedImplements.withComponents, self.debugSelectedImplementComponentKey)
        or {blocks = {}, byVehicle = {}, lineCount = 0}

    table.insert(sections, {title = "Drivetrain", lines = {}, drivetrainView = drivetrainView,
        lineCount = drivetrainView.lineCount, group = "drivetrain", groupTitle = "Drivetrain"})
    if hasHydraulics then
        table.insert(sections, {title = "Hydraulics", lines = {}, hydraulicsView = hydraulicsView,
            lineCount = hydraulicsView.lineCount, group = "hydraulics", groupTitle = "Hydraulics"})
    end
    if isUnderService then
        table.insert(sections, {title = "Service Data", lines = serviceDataLines, group = "service", groupTitle = "Service Data"})
    end
    table.insert(sections, {
        title = "Active States",
        lines = {},
        machineStatesView = machineStatesView,
        lineCount = machineStatesView.lineCount,
        group = "states",
        groupTitle = "Active States"
    })
    table.insert(sections, {
        title = "Active Effects",
        lines = {},
        machineEffectsView = machineEffectsView,
        lineCount = machineEffectsView.lineCount,
        group = "effects",
        groupTitle = "Active Effects"
    })

    if #aiCruiseLines > 0 then
        table.insert(sections, {title = "AI Cruise Control", lines = aiCruiseLines, group = "aiCruise", groupTitle = "AI Cruise Control"})
    end

    table.insert(sections, {
        title = "Implements",
        lines = implementLines,
        lineCount = #implementLines,
        group = "implements",
        groupTitle = "Implements"
    })

    local factorContentTopGap = activeLineHeight * 0.35
    local activeHeadFactorCount = 0
    for _, entry in ipairs(factorEntries) do
        if (tonumber(entry.intensity) or 0) > 0.0001 then
            activeHeadFactorCount = activeHeadFactorCount + 1
        end
    end
    local factorSubsections = {
        {
            subId = "factors:vehicle",
            defaultExpanded = true,
            isHead = true,
            title = string.format("%s (Vehicle | %d/%d active)", headVehicleName, activeHeadFactorCount, #factorEntries)
        }
    }
    for _, desc in ipairs(attachedImplements.supported) do
        local implBlock = implementFactorsView.byVehicle[desc.vehicle]
        table.insert(factorSubsections, {
            subId = "factors:impl:" .. desc.key,
            defaultExpanded = false,
            isHead = false,
            block = implBlock,
            title = implBlock ~= nil
                and string.format("%s (Implement | %s | %d/%d active)", desc.name, tostring(implBlock.operatingMode or "?"), implBlock.activeCount or 0, #implBlock.entries)
                or string.format("%s (Implement | n/a)", desc.name)
        })
    end
    local hasFactorsSection = #factorEntries > 0 or #attachedImplements.supported > 0
    local totalFactorHeight = 0
    if hasFactorsSection and isSectionExpanded("factors") then
        for _, sub in ipairs(factorSubsections) do
            totalFactorHeight = totalFactorHeight + activeLineHeight
            if isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                if sub.isHead then
                    totalFactorHeight = totalFactorHeight
                        + (#factorEntries > 0 and (factorContentTopGap + factorContentLineCount * activeLineHeight) or activeLineHeight)
                        + subExpandedGap
                else
                    totalFactorHeight = totalFactorHeight
                        + (sub.block ~= nil and (sub.block.bodyLineCount * activeLineHeight) or activeLineHeight)
                        + subExpandedGap
                end
            end
        end
    end

    local componentContentTopGap = activeLineHeight * 0.35
    local consumableContentTopGap = activeLineHeight * 0.35
    local componentSubsections = {
        {
            subId = "components:vehicle",
            defaultExpanded = true,
            isHead = true,
            title = string.format(
                "%s (Vehicle | %d comps | cond=%.0f%%)",
                headVehicleName,
                tonumber(componentView.componentCount) or 0,
                math.clamp(tonumber(spec.conditionLevel) or 1, 0, 1) * 100
            )
        }
    }
    for _, desc in ipairs(attachedImplements.withComponents) do
        local implBlock = implementComponentsView.byVehicle[desc.vehicle]
        local implCond = math.clamp(tonumber(desc.spec.conditionLevel) or 1, 0, 1) * 100
        table.insert(componentSubsections, {
            subId = "components:impl:" .. desc.key,
            defaultExpanded = false,
            isHead = false,
            block = implBlock,
            title = implBlock ~= nil
                and string.format("%s (Implement | %d comps | cond=%.0f%%)", desc.name, #implBlock.entries, implCond)
                or string.format("%s (Implement | cond=%.0f%%)", desc.name, implCond)
        })
    end
    local hasComponentsSection = #componentView.sections > 0 or #attachedImplements.withComponents > 0
    local totalComponentHeight = 0
    if hasComponentsSection and isSectionExpanded("components") then
        for _, sub in ipairs(componentSubsections) do
            totalComponentHeight = totalComponentHeight + activeLineHeight
            if isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                if sub.isHead then
                    totalComponentHeight = totalComponentHeight
                        + (#componentView.sections > 0 and (componentContentTopGap + componentLayout.totalHeight) or activeLineHeight)
                        + subExpandedGap
                else
                    totalComponentHeight = totalComponentHeight
                        + (sub.block ~= nil and (sub.block.bodyLineCount * activeLineHeight) or activeLineHeight)
                        + subExpandedGap
                end
            end
        end
    end
    local consumableState = buildConsumableSubsectionsState(
        headVehicleName,
        consumableView,
        consumableLayout,
        attachedImplements.supported,
        activeLineHeight,
        consumableContentTopGap,
        subExpandedGap,
        isSectionExpanded("consumables"),
        isSubSectionExpanded
    )
    local temperatureCardHeight = activeLineHeight * temperatureView.cardLineCount
    local temperatureRowCount = math.ceil(#temperatureView.entries / (temperatureView.columns or 2))
    local totalTemperatureHeight = temperatureRowCount > 0
        and temperatureRowCount * (temperatureCardHeight + activeLineHeight * 0.5)
            + activeLineHeight * ((tonumber(temperatureView.detailLineCount) or 0) + 0.3)
        or 0
    local totalElectricalHeight = electricalView.entry ~= nil
        and activeLineHeight * electricalView.lineCount
        or 0

    local groupedSections = {}
    local sectionOrder = {}
    for _, section in ipairs(sections) do
        local groupId = section.group
        if groupId == nil then
            table.insert(sectionOrder, { section = section })
        elseif groupedSections[groupId] == nil then
            local group = {
                id = groupId,
                title = section.groupTitle or section.title,
                sections = { section }
            }
            groupedSections[groupId] = group
            table.insert(sectionOrder, { group = group })
        else
            table.insert(groupedSections[groupId].sections, section)
        end
    end

    -- Expanded sections own one trailing blank line; collapsed headers stay compact.
    local totalSectionHeight = activeLineHeight
    if isSectionExpanded("overview") then
        totalSectionHeight = totalSectionHeight + #overviewSection.lines * activeLineHeight + sectionGap
    end
    totalSectionHeight = totalSectionHeight + activeLineHeight
    if isSectionExpanded("clogging") then
        totalSectionHeight = totalSectionHeight + cloggingSection.lineCount * activeLineHeight + sectionGap
    end
    for _, entry in ipairs(sectionOrder) do
        if entry.group ~= nil then
            totalSectionHeight = totalSectionHeight + activeLineHeight
            if isSectionExpanded(entry.group.id) then
                for _, section in ipairs(entry.group.sections) do
                    totalSectionHeight = totalSectionHeight + (section.lineCount or math.max(#section.lines, 1)) * activeLineHeight
                end
                totalSectionHeight = totalSectionHeight + sectionGap
            end
        else
            totalSectionHeight = totalSectionHeight + math.max(#entry.section.lines, 1) * activeLineHeight
        end
    end
    if hasFactorsSection then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("factors") then
            totalSectionHeight = totalSectionHeight + totalFactorHeight + sectionGap
        end
    end
    if hasComponentsSection then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("components") then
            totalSectionHeight = totalSectionHeight + totalComponentHeight + sectionGap
        end
    end
    if consumableState.hasSection then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("consumables") then
            totalSectionHeight = totalSectionHeight + consumableState.totalHeight + sectionGap
        end
    end
    if #temperatureView.entries > 0 then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("temperature") then
            totalSectionHeight = totalSectionHeight + totalTemperatureHeight + sectionGap
        end
    end
    if electricalView.entry ~= nil then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("electrical") then
            totalSectionHeight = totalSectionHeight + totalElectricalHeight + sectionGap
        end
    end

    local dynamicHeight = (panel.padding * 2) + activeHeaderSize + totalSectionHeight + 0.02

    local currentY = panel.y + dynamicHeight - panel.padding

    local headerText = string.upper(vehicle:getFullName())
    local headerSize = activeHeaderSize
    local headerWidth = getTextWidth(headerSize, headerText)
    local mode, interval, remaining = AdvancedDamageSystem.getSimulationUpdateMode(vehicle)
    local modeText = g_i18n:getText("ads_debug_update_" .. mode)
    if mode == "waiting" then
        modeText = string.format(modeText, math.ceil(remaining / 1000))
    end
    if interval > 0 then
        modeText = string.format(g_i18n:getText("ads_debug_update_interval"), modeText, interval)
    end
    local modeSize = activeNormalSize
    local modeWidth = getTextWidth(modeSize, modeText)
    local modeMaxWidth = contentWidth * 0.45
    if modeWidth > modeMaxWidth and modeWidth > 0 then
        modeSize = modeSize * modeMaxWidth / modeWidth
        modeWidth = modeMaxWidth
    end
    local modeColor = mode == "inactive" and {0.42, 0.92, 0.86, 1}
        or (mode == "waiting" and {1, 0.82, 0.35, 1} or {0.62, 0.78, 0.95, 1})
    queueText(panel.x + panel.width - panel.padding - modeWidth, currentY,
        modeSize, modeText, modeColor, true)
    local headerMaxWidth = contentWidth - modeWidth - panel.padding
    if headerWidth > headerMaxWidth and headerWidth > 0 then
        headerSize = headerSize * headerMaxWidth / headerWidth
    end
    queueText(textStartX, currentY, headerSize, headerText, {1, 1, 1, 1}, true)
    currentY = currentY - activeHeaderSize - activeLineHeight

    local function drawStateOrTextLines(lines, xPos, maxWidth)
        for _, line in ipairs(lines) do
            local lineColor = line.color or {1, 1, 1, 1}
            local lineSize = activeNormalSize * (line.sizeScale or 1.0)
            local stateRow = line.stateRow
            if stateRow ~= nil then
                queueText(xPos, currentY, lineSize, line.text or "", lineColor, false)

                local barX = xPos + stateRowLayout.barX
                local barY = currentY - activeLineHeight * 0.55
                local barHeight = activeLineHeight * 0.22
                queueRectangle(barX, barY, stateRowLayout.barWidth, barHeight, {0.13, 0.14, 0.17, 0.95})
                if stateRow.progress > 0 then
                    queueRectangle(
                        barX,
                        barY,
                        stateRowLayout.barWidth * stateRow.progress,
                        barHeight,
                        stateRow.barColor
                    )
                end

                queueText(xPos + stateRowLayout.valueX, currentY, lineSize, stateRow.valueText, lineColor, false)
                queueText(xPos + stateRowLayout.rateX, currentY, lineSize, stateRow.rateText, stateRow.rateColor, false)

                local paramsSize = lineSize
                local paramsWidth = getTextWidth(paramsSize, stateRow.paramsText)
                local paramsMaxWidth = math.max(maxWidth - stateRowLayout.paramsX, 0.04)
                if paramsWidth > paramsMaxWidth and paramsWidth > 0 then
                    paramsSize = paramsSize * paramsMaxWidth / paramsWidth
                end
                queueText(
                    xPos + stateRowLayout.paramsX,
                    currentY,
                    paramsSize,
                    stateRow.paramsText,
                    {0.62, 0.66, 0.72, 1},
                    false
                )
            else
                queueText(xPos, currentY, lineSize, line.text or "", lineColor, line.bold == true)
            end
            currentY = currentY - activeLineHeight
        end
    end

    local function drawSection(section)
        if section.drivetrainView ~= nil then
            drawDrivetrainSection({
                x = textStartX,
                topY = currentY,
                width = contentWidth,
                textSize = activeNormalSize,
                lineHeight = activeLineHeight,
                queueText = queueText,
                queueRectangle = queueRectangle
            }, section.drivetrainView)
            currentY = currentY - section.drivetrainView.lineCount * activeLineHeight
            return
        end
        if section.hydraulicsView ~= nil then
            drawHydraulicsSection({
                x = textStartX,
                topY = currentY,
                width = contentWidth,
                textSize = activeNormalSize,
                lineHeight = activeLineHeight,
                queueText = queueText,
                queueRectangle = queueRectangle
            }, section.hydraulicsView)
            currentY = currentY - section.hydraulicsView.lineCount * activeLineHeight
            return
        end
        if section.machineStatesView ~= nil then
            local subX = textStartX + subIndent
            local subWidth = contentWidth - subIndent
            for _, machineEntry in ipairs(section.machineStatesView.machines or {}) do
                currentY = drawSubHeader(
                    machineEntry.subId,
                    machineEntry.title,
                    machineEntry.defaultExpanded,
                    machineEntry.isHead,
                    subX,
                    currentY,
                    subWidth
                )
                if isSubSectionExpanded(machineEntry.subId, machineEntry.defaultExpanded) then
                    local machineStates = machineEntry.states
                    local hasContent = false
                    if #machineStates.breakdownRows > 0 then
                        hasContent = true
                        drawStateOrTextLines(machineStates.breakdownLines, subX, subWidth)
                    end
                    if #machineStates.stateRows > 0 then
                        hasContent = true
                        drawStateOrTextLines(machineStates.stateLines, subX, subWidth)
                    end
                    if not hasContent then
                        queueText(subX, currentY, activeNormalSize, "No active breakdowns or states", {0.55, 0.58, 0.63, 1}, false)
                        currentY = currentY - activeLineHeight
                    end
                    currentY = currentY - subExpandedGap
                end
            end
            return
        end
        if section.machineEffectsView ~= nil then
            local subX = textStartX + subIndent
            local subWidth = contentWidth - subIndent
            for _, machineEntry in ipairs(section.machineEffectsView.machines or {}) do
                currentY = drawSubHeader(
                    machineEntry.subId,
                    machineEntry.title,
                    machineEntry.defaultExpanded,
                    machineEntry.isHead,
                    subX,
                    currentY,
                    subWidth
                )
                if isSubSectionExpanded(machineEntry.subId, machineEntry.defaultExpanded) then
                    local machineEffects = machineEntry.effects
                    if #machineEffects.effectLines > 0 then
                        drawStateOrTextLines(machineEffects.effectLines, subX, subWidth)
                    else
                        queueText(subX, currentY, activeNormalSize, "No active effects", {0.55, 0.58, 0.63, 1}, false)
                        currentY = currentY - activeLineHeight
                    end
                    currentY = currentY - subExpandedGap
                end
            end
            return
        end
        local sectionLines = section.lines or {}
        if section.cloggingSourcesView ~= nil then
            -- Current clogging line(s) first, then the sources preview below them.
            for _, line in ipairs(sectionLines) do
                queueText(textStartX, currentY, activeNormalSize * (line.sizeScale or 1.0), line.text or "",
                    line.color or {1, 1, 1, 1}, line.bold == true)
                currentY = currentY - activeLineHeight
            end
            drawCloggingSourcesSection({
                x = textStartX,
                topY = currentY,
                width = contentWidth,
                textSize = activeNormalSize,
                lineHeight = activeLineHeight,
                queueText = queueText,
                queueRectangle = queueRectangle
            }, section.cloggingSourcesView)
            currentY = currentY - section.cloggingSourcesView.lineCount * activeLineHeight
            return
        end
        if #sectionLines == 0 then
            currentY = currentY - activeLineHeight
            return
        end

        drawStateOrTextLines(sectionLines, textStartX, contentWidth)
    end

    local function drawGroup(groupId, title, groupSections)
        registerButton(groupId, textStartX, currentY - activeLineHeight * 1.1, contentWidth, activeLineHeight * 1.3)
        queueText(textStartX, currentY, sectionHeaderSize, getToggleMarker(groupId) .. string.upper(title), {1, 1, 1, 1}, true)
        currentY = currentY - activeLineHeight

        if isSectionExpanded(groupId) then
            for _, section in ipairs(groupSections) do
                drawSection(section)
            end
            currentY = currentY - sectionGap
        end
    end

    drawGroup("overview", "Overall", { overviewSection })
    drawGroup("clogging", "Clogging", { cloggingSection })

    if hasFactorsSection then
        registerButton("factors", textStartX, currentY - activeLineHeight * 1.1, contentWidth, activeLineHeight * 1.3)
        queueText(
            textStartX,
            currentY,
            sectionHeaderSize,
            getToggleMarker("factors") .. factorSectionTitle,
            {1, 1, 1, 1},
            true
        )
        currentY = currentY - activeLineHeight
        if isSectionExpanded("factors") then
            local factorGridX = textStartX + subIndent
            local factorGridWidth = contentWidth - subIndent
            for _, sub in ipairs(factorSubsections) do
                currentY = drawSubHeader(
                    sub.subId,
                    sub.title,
                    sub.defaultExpanded,
                    sub.isHead,
                    factorGridX,
                    currentY,
                    factorGridWidth
                )
                if isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                    if sub.isHead then
                        if #factorEntries > 0 then
                            currentY = currentY - factorContentTopGap
                            local factorColumnGap = 0.006
                            local factorColumnWidth = (factorGridWidth - factorColumnGap * 3) / 4
                            local factorLineSize = activeNormalSize
                            local factorBarWidth = 0.034
                            local factorBarHeight = activeLineHeight * 0.25
                            local factorTextInset = 0.002
                            local factorNameWidth = 0
                            for _, entry in ipairs(factorEntries) do
                                factorNameWidth = math.max(
                                    factorNameWidth,
                                    getTextWidth(
                                        factorLineSize,
                                        tostring(entry.debugName or entry.id or "?")
                                    )
                                )
                            end
                            local factorValueOffset = factorTextInset
                                + factorNameWidth
                                + getTextWidth(factorLineSize, " ")
                            local factorBarOffset = factorValueOffset
                                + getTextWidth(factorLineSize, "100.0%")
                                + getTextWidth(factorLineSize, "    ")

                            local factorGroupGap = activeLineHeight * factorGroupGapLines
                            for columnIndex, columnDefinition in ipairs(factorColumnDefinitions) do
                                local columnX = factorGridX
                                    + (columnIndex - 1) * (factorColumnWidth + factorColumnGap)
                                local columnY = currentY
                                local hasDrawnGroup = false

                                for _, groupDefinition in ipairs(columnDefinition.groups) do
                                    local groupEntries = factorsByGroup[groupDefinition.id] or {}
                                    if #groupEntries > 0 then
                                        if hasDrawnGroup then
                                            columnY = columnY - factorGroupGap
                                        end
                                        hasDrawnGroup = true

                                        local groupTopY = columnY
                                        local groupLineCount = 3 + #groupEntries
                                        local groupHeight = groupLineCount * activeLineHeight
                                        queueRectangle(
                                            columnX,
                                            groupTopY - groupHeight + activeLineHeight * 0.12,
                                            factorColumnWidth,
                                            groupHeight,
                                            {0.06, 0.08, 0.11, 0.20}
                                        )
                                        queueText(
                                            columnX,
                                            groupTopY - activeLineHeight * 0.55,
                                            sectionHeaderSize,
                                            groupDefinition.label,
                                            {0.82, 0.90, 1.0, 1},
                                            true
                                        )
                                        queueRectangle(
                                            columnX,
                                            groupTopY - activeLineHeight * 1.50,
                                            factorColumnWidth,
                                            activeLineHeight * 0.10,
                                            {0.34, 0.37, 0.42, 0.90}
                                        )

                                        local entryY = groupTopY - activeLineHeight * 1.78
                                        for _, entry in ipairs(groupEntries) do
                                            local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
                                            local isActive = intensity > 0.0001
                                            local isSelected = entry.id == self.debugSelectedFactorId
                                            local factorColor = entry.color or getFactorIntensityColor(intensity)
                                            local barX = columnX + factorBarOffset
                                            local barY = entryY - activeLineHeight * 0.56

                                            registerButton(
                                                "factor:" .. tostring(entry.id),
                                                columnX,
                                                entryY - activeLineHeight * 0.82,
                                                factorColumnWidth,
                                                activeLineHeight * 0.92,
                                                "factor",
                                                entry.id
                                            )
                                            if isSelected then
                                                queueRectangle(
                                                    columnX,
                                                    entryY - activeLineHeight * 0.82,
                                                    factorColumnWidth,
                                                    activeLineHeight * 0.92,
                                                    {0.24, 0.55, 0.90, 0.16}
                                                )
                                            end

                                            queueText(
                                                columnX,
                                                entryY,
                                                factorLineSize,
                                                tostring(entry.debugName or entry.id or "?"),
                                                factorColor,
                                                false
                                            )
                                            queueText(
                                                columnX + factorValueOffset,
                                                entryY,
                                                factorLineSize,
                                                string.format("%.1f%%", intensity * 100),
                                                factorColor,
                                                false
                                            )
                                            queueRectangle(barX, barY, factorBarWidth, factorBarHeight, {0.13, 0.14, 0.17, 0.95})
                                            if isActive then
                                                queueRectangle(barX, barY, factorBarWidth * intensity, factorBarHeight, factorColor)
                                            end
                                            entryY = entryY - activeLineHeight
                                        end

                                        columnY = groupTopY - groupHeight
                                    end
                                end
                            end

                            local factorDetailY = currentY - factorGridLineCount * activeLineHeight
                            local factorDetailText = "Click a factor to show its detailed formula"
                            local factorDetailColor = {0.46, 0.49, 0.54, 0.82}
                            if selectedFactorEntry ~= nil then
                                local formatText = selectedFactorEntry.isPeakHold == true
                                    and "%s | %s | inputs: %s | result: %.1f%% (peak)"
                                    or "%s | %s | inputs: %s | result: %.1f%%"
                                factorDetailText = string.format(
                                    formatText,
                                    tostring(selectedFactorEntry.debugName or selectedFactorEntry.id or "?"),
                                    tostring(selectedFactorEntry.formula or ""),
                                    tostring(selectedFactorEntry.diagnostic or ""),
                                    math.clamp(tonumber(selectedFactorEntry.intensity) or 0, 0, 1) * 100
                                )
                                factorDetailColor = selectedFactorEntry.color or {0.82, 0.90, 1.0, 1}
                            end
                            local factorDetailSize = activeNormalSize
                            local factorDetailWidth = getTextWidth(factorDetailSize, factorDetailText)
                            if factorDetailWidth > factorGridWidth and factorDetailWidth > 0 then
                                factorDetailSize = factorDetailSize * factorGridWidth / factorDetailWidth
                            end
                            queueText(
                                factorGridX + 0.002,
                                factorDetailY,
                                factorDetailSize,
                                factorDetailText,
                                factorDetailColor,
                                false
                            )

                            currentY = currentY - factorContentLineCount * activeLineHeight - subExpandedGap
                        else
                            queueText(factorGridX, currentY, activeNormalSize, "No factors", {0.55, 0.58, 0.63, 1}, false)
                            currentY = currentY - activeLineHeight - subExpandedGap
                        end
                    elseif sub.block ~= nil then
                        drawImplementFactorsBlock({
                            x = factorGridX,
                            topY = currentY,
                            width = factorGridWidth,
                            textSize = activeNormalSize,
                            lineHeight = activeLineHeight,
                            queueText = queueText,
                            queueRectangle = queueRectangle,
                            registerButton = registerButton
                        }, sub.block)
                        currentY = currentY - sub.block.bodyLineCount * activeLineHeight - subExpandedGap
                    else
                        queueText(factorGridX, currentY, activeNormalSize, "No implement factors", {0.55, 0.58, 0.63, 1}, false)
                        currentY = currentY - activeLineHeight - subExpandedGap
                    end
                end
            end
            currentY = currentY - sectionGap
        end
    end

    if hasComponentsSection then
        registerButton("components", textStartX, currentY - activeLineHeight * 1.1, contentWidth, activeLineHeight * 1.3)
        queueText(
            textStartX,
            currentY,
            sectionHeaderSize,
            getToggleMarker("components") .. componentView.title,
            {1, 1, 1, 1},
            true
        )
        currentY = currentY - activeLineHeight
        if isSectionExpanded("components") then
            local compSubX = textStartX + subIndent
            local compSubWidth = contentWidth - subIndent
            for _, sub in ipairs(componentSubsections) do
                currentY = drawSubHeader(
                    sub.subId,
                    sub.title,
                    sub.defaultExpanded,
                    sub.isHead,
                    compSubX,
                    currentY,
                    compSubWidth
                )
                if isSubSectionExpanded(sub.subId, sub.defaultExpanded) then
                    if sub.isHead then
                        if #componentView.sections > 0 then
                            currentY = currentY - componentContentTopGap
                            drawComponentGrid({
                                self = self,
                                vehicle = vehicle,
                                gridX = compSubX,
                                gridWidth = compSubWidth,
                                topY = currentY,
                                textSize = activeNormalSize,
                                headerSize = sectionHeaderSize,
                                lineHeight = activeLineHeight,
                                queueText = queueText,
                                queueRectangle = queueRectangle,
                                registerButton = registerButton
                            }, componentView, componentLayout)
                            currentY = currentY - componentLayout.totalHeight - subExpandedGap
                        else
                            queueText(compSubX, currentY, activeNormalSize, "No components", {0.55, 0.58, 0.63, 1}, false)
                            currentY = currentY - activeLineHeight - subExpandedGap
                        end
                    elseif sub.block ~= nil then
                        drawImplementComponentsBlock({
                            x = compSubX,
                            topY = currentY,
                            width = compSubWidth,
                            textSize = activeNormalSize,
                            lineHeight = activeLineHeight,
                            queueText = queueText,
                            queueRectangle = queueRectangle,
                            registerButton = registerButton
                        }, sub.block)
                        currentY = currentY - sub.block.bodyLineCount * activeLineHeight - subExpandedGap
                    else
                        queueText(compSubX, currentY, activeNormalSize, "No implement components", {0.55, 0.58, 0.63, 1}, false)
                        currentY = currentY - activeLineHeight - subExpandedGap
                    end
                end
            end
            currentY = currentY - sectionGap
        end
    end

    currentY = drawConsumableSubsections({
        self = self,
        vehicle = vehicle,
        consumableView = consumableView,
        textStartX = textStartX,
        contentWidth = contentWidth,
        subIndent = subIndent,
        currentY = currentY,
        sectionHeaderSize = sectionHeaderSize,
        activeNormalSize = activeNormalSize,
        activeLineHeight = activeLineHeight,
        consumableContentTopGap = consumableContentTopGap,
        subExpandedGap = subExpandedGap,
        sectionGap = sectionGap,
        registerButton = registerButton,
        queueText = queueText,
        queueRectangle = queueRectangle,
        getToggleMarker = getToggleMarker,
        isSectionExpanded = isSectionExpanded,
        drawSubHeader = drawSubHeader,
        isSubSectionExpanded = isSubSectionExpanded
    }, consumableState)

    if #temperatureView.entries > 0 then
        registerButton("temperature", textStartX, currentY - activeLineHeight * 1.1, panel.width - panel.padding * 2, activeLineHeight * 1.3)
        queueText(
            textStartX,
            currentY,
            sectionHeaderSize,
            getToggleMarker("temperature") .. temperatureView.title,
            {1, 1, 1, 1},
            true
        )
        currentY = currentY - activeLineHeight
        if isSectionExpanded("temperature") then
            drawTemperatureCards({
                self = self,
                gridX = textStartX,
                gridWidth = panel.width - panel.padding * 2,
                topY = currentY,
                textSize = activeNormalSize,
                headerSize = sectionHeaderSize,
                lineHeight = activeLineHeight,
                queueText = queueText,
                queueRectangle = queueRectangle,
                registerButton = registerButton
            }, temperatureView)
            currentY = currentY - totalTemperatureHeight
            currentY = currentY - sectionGap
        end
    end

    if electricalView.entry ~= nil then
        registerButton("electrical", textStartX, currentY - activeLineHeight * 1.1, panel.width - panel.padding * 2, activeLineHeight * 1.3)
        queueText(
            textStartX,
            currentY,
            sectionHeaderSize,
            getToggleMarker("electrical") .. "ELECTRICAL",
            {1, 1, 1, 1},
            true
        )
        currentY = currentY - activeLineHeight
        if isSectionExpanded("electrical") then
            drawElectricalCard({
                gridX = textStartX,
                gridWidth = panel.width - panel.padding * 2,
                topY = currentY,
                textSize = activeNormalSize,
                headerSize = sectionHeaderSize,
                lineHeight = activeLineHeight,
                queueText = queueText,
                queueRectangle = queueRectangle
            }, electricalView)
            currentY = currentY - totalElectricalHeight
            currentY = currentY - sectionGap
        end
    end

    for _, entry in ipairs(sectionOrder) do
        if entry.group ~= nil then
            local group = entry.group
            drawGroup(group.id, group.title, group.sections)
        else
            drawSection(entry.section)
            currentY = currentY - sectionGap
        end
    end

    cache.lastUpdateTime = now
    cache.vehicle = vehicle
    cache.background = panel.background ~= nil and {
        path = panel.background,
        x = panel.x,
        y = panel.y,
        width = panel.width,
        height = dynamicHeight,
        color = {0, 0, 0, 0.7}
    } or nil
    cache.commands = queuedCommands
    cache.rectangles = queuedRectangles
    cache.buttons = registeredButtons

    M.renderActiveVehicleDebugCache(self, cache)
end
