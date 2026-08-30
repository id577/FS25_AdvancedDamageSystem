ADS_DebugPanel = ADS_DebugPanel or {}

local M = ADS_DebugPanel

M.COMPONENT_SHORT_NAMES = {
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
    hitchLiftCylinders = "Lift Cyl.",
    threePointHitch = "3-Point Hitch",
    brakeMechanisms = "Brakes",
    steeringMechanism = "Steering",
    frontDriveAxle = "Front Axle"
}

function M.initialize(hud)
    hud.activeVehicleDebugPanel = {
        x = 0.20,
        y = 0.0269,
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

    M.getSectionStates(hud)
end

function M.setVisible(hud, isVisible)
    hud.activeVehicleDebugPanel.isVisible = isVisible == true
end

function M.onVehicleChanged(hud, vehicle)
    if hud.vehicle == vehicle then
        return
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

    if hud.debugMouse ~= nil then
        hud.debugMouse.hoverId = nil
    end
end

function M.draw(hud)
    if ADS_Config.DEBUG
        and g_currentMission.isMasterUser
        and hud.vehicle ~= nil
        and hud.activeVehicleDebugPanel.isVisible then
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
            electrical = false,
            implements = false,
            service = false,
            breakdowns = false,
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
                    local sectionStates = M.getSectionStates(hud)
                    sectionStates[hitButton.id] = not sectionStates[hitButton.id]

                    local cache = hud.activeVehicleDebugCache
                    cache.lastUpdateTime = -math.huge
                    cache.commands = nil
                    cache.background = nil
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

function M.getVehicleTypeCategoryLabel(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or {}
    return string.format(
        "%s/%s/%s",
        tostring(capabilities.baseVehicleType or "-"),
        tostring(capabilities.primaryStoreCategory or "-"),
        tostring(capabilities.resolvedVehicleType or "-")
    )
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
    local activeHeaderSize = activeFontSize
    local activeNormalSize = activeFontSize
    local activeLineHeight = panel.lineHeight + fontStep
    local sectionGap = activeLineHeight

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

    local function registerButton(groupId, x, y, width, height)
        if groupId == nil then
            return
        end

        table.insert(registeredButtons, {
            id = groupId,
            x = x,
            y = y,
            width = width,
            height = height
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

    local function getTempColor(temp)
        if temp > 105 then
            return {1, 0.6, 0.6, 1}
        elseif temp > 95 then
            return {1, 1, 0.6, 1}
        end

        return {0.6, 0.8, 1, 1}
    end

    local function packEntries(entries, maxPerLine, color, sizeScale)
        local lines = {}
        if #entries == 0 then
            addLine(lines, "None", color, sizeScale)
            return lines
        end

        local lineEntries = {}
        for i, entry in ipairs(entries) do
            table.insert(lineEntries, entry)
            if #lineEntries >= maxPerLine or i == #entries then
                addLine(lines, table.concat(lineEntries, ", "), color, sizeScale)
                lineEntries = {}
            end
        end

        return lines
    end

    local function listToString(list)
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

    local function getBreakdownSourceLabel(source)
        if source == ADS_Breakdowns.SOURCES.POOR_PARTS then
            return "PARTS"
        elseif source == ADS_Breakdowns.SOURCES.QUICK_FIX then
            return "QFIX"
        elseif source == ADS_Breakdowns.SOURCES.COMPONENT_STRESS then
            return "COMP"
        end
        return "RAND"
    end

    local breakdownEntries = {}
    if spec.activeBreakdowns and next(spec.activeBreakdowns) ~= nil then
        for id, breakdown in pairs(spec.activeBreakdowns) do
            local visible = breakdown.isVisible and "V" or "-"
            local selected = breakdown.isSelectedForRepair and "S" or "-"
            local active = breakdown.isActive ~= false and "A" or "-"
            local resumeTimerS = math.max((tonumber(breakdown.resumeTimer) or 0) / 1000, 0)
            local source = getBreakdownSourceLabel(breakdown.source)
            local stage = tonumber(breakdown.stage) or 0

            table.insert(breakdownEntries, string.format(
                "%s[st:%d|rs:%.0fs|%s%s%s|src:%s]",
                id,
                stage,
                resumeTimerS,
                visible,
                selected,
                active,
                source
            ))
        end
    end
    table.sort(breakdownEntries)
    local breakdownLines = packEntries(breakdownEntries, 4, {1, 0.8, 0.8, 1}, 0.95)

    local effectEntries = {}
    if spec.activeEffects and next(spec.activeEffects) ~= nil then
        for id, effect in pairs(spec.activeEffects) do
            table.insert(effectEntries, string.format("%s:%.2f", id, effect.value))
        end
    end
    table.sort(effectEntries)
    local effectLines = packEntries(effectEntries, 4, {0.8, 0.8, 1, 1}, 0.95)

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

    local function formatAppliedMultiplier(value)
        local formatted = string.format("%.2f", tonumber(value) or 0)
        formatted = formatted:gsub("(%..-)0+$", "%1")
        formatted = formatted:gsub("%.$", "")
        return "x" .. formatted
    end

    local batteryDbg = spec.debugData.battery or {}

    local overviewLines = {}
    local cloggingLines = {}
    local vehicleCapabilities = spec.adsVehicleCapabilities or {}
    local weatherFactor = tonumber((ADS_Main ~= nil and ADS_Main.currentWeatherFactor) or 1.0) or 1.0
    local dirtLevel = tonumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() or 0) or 0
    local radiatorClogging = tonumber(spec.radiatorClogging or 0) or 0
    local lubricationLevel = ADS_Consumables.getLowestSupportedLubricationLevel(vehicle)
    local paintState = math.max(1 - (tonumber(vehicle.getWearTotalAmount ~= nil and vehicle:getWearTotalAmount() or 0) or 0), 0)
    local radiatorDbg = spec.debugData.radiator or {}
    local radiatorMultiplier = tonumber(radiatorDbg.totalMultiplier or 0) or 0
    local cloggingIsOnField = radiatorDbg.isOnField == true
    local cloggingHasDust = radiatorDbg.hasDust == true
    local cloggingHasDebris = radiatorDbg.hasDebris == true
    local cloggingWetnessFactor = tonumber(radiatorDbg.baseWetnessFactor or 1) or 1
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

    addLine(cloggingLines, string.format(
        "Clogging: Dirt %.2f%% | Rad: %.2f%% (%s) | field: %s, dust: %s, derbis: %s, wtf: %.3f",
        asPercent(dirtLevel),
        asPercent(radiatorClogging),
        formatAppliedMultiplier(radiatorMultiplier),
        tostring(cloggingIsOnField),
        tostring(cloggingHasDust),
        tostring(cloggingHasDebris),
        cloggingWetnessFactor
    ), {1, 1, 1, 1}, 0.95)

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
    local activeFactorCount = 0
    local maxFactorIntensity = 0
    local maxFactorEntry = nil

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

    for _, columnDefinition in ipairs(factorColumnDefinitions) do
        for _, groupDefinition in ipairs(columnDefinition.groups) do
            factorsByGroup[groupDefinition.id] = {}
        end
    end

    for _, entry in ipairs(factorEntries) do
        local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
        entry.intensity = intensity
        entry.color = getFactorIntensityColor(intensity)
        if intensity > 0.0001 then
            activeFactorCount = activeFactorCount + 1
        end
        if intensity > maxFactorIntensity or maxFactorEntry == nil then
            maxFactorIntensity = intensity
            maxFactorEntry = entry
        end
        factorsByGroup[entry.group] = factorsByGroup[entry.group] or {}
        table.insert(factorsByGroup[entry.group], entry)
    end

    local factorContentLineCount = 0
    for _, columnDefinition in ipairs(factorColumnDefinitions) do
        local columnLineCount = 0
        for _, groupDefinition in ipairs(columnDefinition.groups) do
            local groupEntries = factorsByGroup[groupDefinition.id] or {}
            if #groupEntries > 0 then
                columnLineCount = columnLineCount + 1 + #groupEntries
            end
        end
        columnDefinition.lineCount = columnLineCount
        factorContentLineCount = math.max(factorContentLineCount, columnLineCount)
    end

    local factorFrame = spec.factorFrame or {}
    local factorSectionTitle = string.format(
        "Factors  active %d/%d | max: %s %.3f | frame: %d",
        activeFactorCount,
        #factorEntries,
        tostring(activeFactorCount > 0 and maxFactorEntry ~= nil and (maxFactorEntry.debugName or maxFactorEntry.id) or "-"),
        maxFactorIntensity,
        math.floor(tonumber(factorFrame.generation) or 0)
    )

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

    local assemblyTextSizeScale = (activeNormalSize + self:scalePixelToScreenHeight(1)) / activeNormalSize
    local componentTextSizeScale = 1.0
    local componentSections = {}
    for _, systemDefinition in ipairs((ADS_Components ~= nil and ADS_Components.REGISTRY) or {}) do
        local componentLines = {}

        for _, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
            local assemblyLines = {}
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
                    table.insert(assemblyLines, {
                        text = string.format(
                            "  %s R:%.1f%% E:%.1f%% S:%.1f%% (-%.1f%%/h)",
                            getComponentDebugName(componentDefinition),
                            (tonumber(componentState.resource) or 0) * 100,
                            (tonumber(componentState.efficiency) or 0) * 100,
                            (tonumber(componentState.stress) or 0) * 100,
                            resourceLossPerHour * 100
                        ),
                        color = {0.82, 0.92, 1.0, 1},
                        sizeScale = componentTextSizeScale
                    })
                end
            end

            if #assemblyLines > 0 then
                table.insert(componentLines, {
                    text = " " .. getComponentDebugName(assemblyDefinition),
                    color = {1.0, 0.92, 0.68, 1},
                    sizeScale = assemblyTextSizeScale
                })
                for _, line in ipairs(assemblyLines) do
                    table.insert(componentLines, line)
                end
            end
        end

        table.insert(componentSections, {
            title = string.format(
                "%s R:%.1f%%",
                getComponentDebugName(systemDefinition),
                (tonumber(ADS_Components.getComponentSystemResource(vehicle, systemDefinition.id)) or 0) * 100
            ),
            lines = componentLines
        })
    end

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
    local maintenanceInterval = math.max(tonumber(ADS_Config.MAINTENANCE.INTERVAL) or 5, 0.0001)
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
        "%.0f%% | lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | ctm: %.1f%% (+%.2f%%/h) | fc: %.1f%% (+%.2f%%/h) | Engine Air Supply: %.1f%% | AI: %.2f%% (+%.2f%%/h) | AF: %.2f%% (+%.2f%%/h)",
        (tonumber(spec.engineLubricationLevel) or 0) * 100,
        (tonumber(motorOil.level) or 0) * 100,
        perHourPercent(engineConsumablesDbg.levelToReducePerInterval),
        (tonumber(motorOil.quality) or 0) * 100,
        perHourPercent(engineConsumablesDbg.qualityToReducePerInterval),
        (tonumber(motorOil.contamination) or 0) * 100,
        perHourPercent(engineConsumablesDbg.passedByFilterPerInterval),
        (tonumber(consumables.oilFilter.clogging) or 0) * 100,
        perHourPercent(engineConsumablesDbg.filterContaminationPerInterval),
        (tonumber(spec.engineAirSupplyLevel) or 0) * 100,
        (tonumber(spec.airIntakeClogging) or 0) * 100,
        perHourPercent(airIntakeDbg.cloggingToAddPerInterval),
        (tonumber(consumables.airFilter.clogging) or 0) * 100,
        perHourPercent(airFilterDbg.cloggingToAddPerInterval)
    ), {0.72, 0.95, 0.72, 1}, 0.95)
    addLine(engineLubLines, string.format(
        "Engine deposits: %.1f%% | mode: %s | delta: %+.2f%%/min | equivalent idle: %.1f min | oil contamination: x%.2f",
        (tonumber(engineDeposits.level) or 0) * 100,
        tostring(engineConsumablesDbg.engineDepositMode or "unknown"),
        (tonumber(engineConsumablesDbg.engineDepositDeltaPerSecond) or 0) * 60 * 100,
        (tonumber(engineConsumablesDbg.engineDepositEquivalentSeconds) or 0) / 60,
        tonumber(engineConsumablesDbg.contaminationMultiplier)
            or (1 + (tonumber(engineDeposits.level) or 0)
                * (tonumber(
                    ADS_Config.CONSUMABLES.ENGINE_DEPOSITS.MOTOR_OIL_CONTAMINATION_MAXIMUM_INCREASE
                ) or 1.0))
    ), {0.95, 0.76, 0.42, 1}, 0.95)

    local transmissionHydraulicLubLines = {}
    addLine(transmissionHydraulicLubLines, string.format(
        "%.0f%% | lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | ctm: %.1f%% (+%.2f%%/h) | fc: %.1f%% (+%.2f%%/h)",
        (tonumber(spec.transmissionHydraulicLubricationLevel) or 0) * 100,
        (tonumber(transmissionHydraulicOil.level) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.levelToReducePerInterval),
        (tonumber(transmissionHydraulicOil.quality) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.qualityToReducePerInterval),
        (tonumber(transmissionHydraulicOil.contamination) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.passedByFilterPerInterval),
        (tonumber(consumables.transmissionHydraulicOilFilter.clogging) or 0) * 100,
        perHourPercent(transHydConsumablesDbg.filterContaminationPerInterval)
    ), {0.72, 0.90, 1.0, 1}, 0.95)

    local fuelFilterLines = {}
    addLine(fuelFilterLines, string.format(
        "clg: %.1f%% (+%.2f%%/h) | cons: %.1f%% (q: %.3f, inf: %.3f) | sys: %.1f%% (q: %.3f, inf: %.3f) | m: %.3f",
        (tonumber(consumables.fuelFilter.clogging) or 0) * 100,
        perHourPercent(fuelFilterDbg.cloggingToAddPerInterval),
        (tonumber(fuelFilterDbg.currentFuelUsageRatio) or 0) * 100,
        tonumber(fuelFilterDbg.consumptionFactor) or 0,
        tonumber(fuelFilterDbg.consumptionInfluence) or 0,
        (tonumber(fuelFilterDbg.fuelSystemResource) or 0) * 100,
        tonumber(fuelFilterDbg.systemWearFactor) or 0,
        tonumber(fuelFilterDbg.wearInfluence) or 0,
        tonumber(fuelFilterDbg.totalMultiplier) or 1
    ), {1.0, 0.86, 0.55, 1}, 0.95)

    local coolantLines = {}
    addLine(coolantLines, string.format(
        "lvl: %.1f%% (-%.2f%%/h) | qlt: %.1f%% (-%.2f%%/h) | boil: %.1fC (q: %.3f, inf: %.3f) | sys: %.1f%% (q: %.3f, inf: %.3f, m: %.3f)",
        (tonumber(coolant.level) or 0) * 100,
        perHourPercent(coolantDbg.levelToReducePerInterval),
        (tonumber(coolant.quality) or 0) * 100,
        perHourPercent(coolantDbg.qualityToReducePerInterval),
        tonumber(coolantDbg.engineTemperature) or 0,
        tonumber(coolantDbg.boilCurve) or 0,
        tonumber(coolantDbg.boilInfluence) or 0,
        (tonumber(coolantDbg.coolingSystemResource) or 0) * 100,
        tonumber(coolantDbg.systemWearFactor) or 0,
        tonumber(coolantDbg.wearInfluence) or 0,
        tonumber(coolantDbg.qualityMultiplier) or 1
    ), {0.55, 0.90, 1.0, 1}, 0.95)

    local batteryConsumableLines = {}
    addLine(batteryConsumableLines, string.format(
        "health: %.1f%% (-%.3f%%/h) | mode: %s | base: %.3f | soc: %.1f%% (q: %.3f, m: %.3f) | temp: %.1fC (q: %.3f, inf: %.3f) | vib r/s: %.3f/%.3f (q: %.3f, field: %.2f, inf: %.3f) | m: %.3f",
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
        if kind == "chassis" then
            addLine(lines, string.format(
                "lvl: %.1f%% (-%.3f%%/h) | base: %.3f | drive: %.3f | vib: %.3f (q: %.3f) | steer: %.3f | stationary: %.3f (q: %.3f) | m: %.3f | sp: %.2f",
                asPercent(spec[levelKey] or 1),
                perHourPercent(dbg.levelToReducePerInterval),
                tonumber(dbg.baseRate) or 0,
                tonumber(dbg.driveInfluence) or 0,
                tonumber(dbg.vibrationInfluence) or 0,
                tonumber(dbg.vibrationCurve) or 0,
                tonumber(dbg.steeringInfluence) or 0,
                tonumber(dbg.stationarySteeringInfluence) or 0,
                tonumber(dbg.stationarySteeringCurve) or 0,
                tonumber(dbg.totalMultiplier) or 1,
                tonumber(dbg.speed) or 0
            ), {0.92, 0.82, 0.55, 1}, 0.95)
        elseif kind == "exposed" then
            addLine(lines, string.format(
                "lvl: %.1f%% (-%.3f%%/h) | base: %.3f | work: %.3f (%s) | dirt: %.1f%% q/inf: %.3f/%.3f | wet: %.3f (%s) | m: %.3f",
                asPercent(spec[levelKey] or 1),
                perHourPercent(dbg.levelToReducePerInterval),
                tonumber(dbg.baseRate) or 0,
                tonumber(dbg.workingInfluence) or 0,
                tostring(dbg.isWorking == true),
                asPercent(dbg.dirtLevel or 0),
                tonumber(dbg.dirtCurve) or 0,
                tonumber(dbg.dirtInfluence) or 0,
                tonumber(dbg.moistureInfluence) or 0,
                tostring(dbg.isWetWeather == true),
                tonumber(dbg.totalMultiplier) or 1
            ), {0.92, 0.82, 0.55, 1}, 0.95)
        else
            addLine(lines, string.format(
                "lvl: %.1f%% (-%.3f%%/h) | base: %.3f | work: %.3f (%s) | m: %.3f",
                asPercent(spec[levelKey] or 1),
                perHourPercent(dbg.levelToReducePerInterval),
                tonumber(dbg.baseRate) or 0,
                tonumber(dbg.workingInfluence) or 0,
                tostring(dbg.isWorking == true),
                tonumber(dbg.totalMultiplier) or 1
            ), {0.92, 0.82, 0.55, 1}, 0.95)
        end
        table.insert(lubricationPointSections, {title = title, lines = lines, group = "consumables"})
    end

    addLubricationPointSection("Work Unit Grease", "workUnitLubricationEnabled", "workUnitLubricationLevel", "workUnit", "work")
    addLubricationPointSection("Chassis Grease", "frontAxleSteeringLubricationEnabled", "chassisLubricationLevel", "chassis", "chassis")
    addLubricationPointSection("Loader Grease", "loaderEquipmentLubricationEnabled", "loaderLubricationLevel", "loader", "exposed")
    addLubricationPointSection("Hitch Grease", "hitchLubricationEnabled", "hitchLubricationLevel", "hitch", "exposed")

    local engineTempLines = {}
    addLine(engineTempLines, string.format(
        "T: %.1fC (raw: %.1fC) | ts: %.3f | k/s/w: %.2f/%.3f/%.3f | h/c: %.3f/%.3f | lub: %.3f/%.3f | coolant q/l: %.3f/%.3f red: %.3f/%.3f eff: %.3f | r/s/c: %.3f/%.3f/%.3f",
        spec.engineTemperature,
        spec.rawEngineTemperature or spec.engineTemperature or -99,
        spec.thermostatState,
        spec.debugData.engineTemp.kp,
        spec.debugData.engineTemp.stiction,
        spec.debugData.engineTemp.waxSpeed,
        spec.debugData.engineTemp.totalHeat,
        spec.debugData.engineTemp.totalCooling,
        spec.debugData.engineTemp.lubricationHeatFactor or 0,
        spec.debugData.engineTemp.lubricationExtraHeat or 0,
        spec.debugData.engineTemp.coolantQualityFactor or 0,
        spec.debugData.engineTemp.coolantLevelFactor or 0,
        spec.debugData.engineTemp.coolantQualityCoolingReduction or 0,
        spec.debugData.engineTemp.coolantLevelCoolingReduction or 0,
        spec.debugData.engineTemp.coolantCoolingMultiplier or 1,
        spec.debugData.engineTemp.radiatorCooling,
        spec.debugData.engineTemp.speedCooling,
        spec.debugData.engineTemp.convectionCooling
    ), getTempColor(spec.engineTemperature), 0.95)

    local hasActiveCVTAddon = AdvancedDamageSystem.hasCVTAddon(vehicle)

    local transmissionType = ADS_VehicleProfile.getTransmissionType(vehicle)
    local showTransmissionSection = spec.transmissionTemperature ~= nil
    local transmissionTempLines = {}
    if showTransmissionSection then
        addLine(transmissionTempLines, string.format(
            "T: %.1fC (raw: %.1fC) | flow: %.3f (want/rate: %.3f/%.3f) | h: %.3f (tr/hyd: %.3f/%.3f; l/s/a/ws: %.2f/%.2f/%.2f/%.2f; hyd s/h/m: %.3f/%.3f/%.3f) | c: %.3f(r/s/c: %.3f/%.3f/%.3f) | cvt slip: a/l=%d/%d eh=%.3f",
            spec.transmissionTemperature,
            spec.rawTransmissionTemperature or spec.transmissionTemperature,
            spec.oilCoolerFlow,
            spec.debugData.transmissionTemp.oilCoolerDesiredFlow or 0,
            spec.debugData.transmissionTemp.oilCoolerFlowRate or 0,
            spec.debugData.transmissionTemp.totalHeat or 0,
            spec.debugData.transmissionTemp.transmissionHeat or 0,
            spec.debugData.transmissionTemp.hydraulicHeat or 0,
            spec.debugData.transmissionTemp.loadFactor or 0,
            spec.debugData.transmissionTemp.slipFactor or 0,
            spec.debugData.transmissionTemp.accFactor or 0,
            spec.debugData.transmissionTemp.wheelSlipFactor or 0,
            spec.debugData.transmissionTemp.hydraulicSteeringHeat or 0,
            spec.debugData.transmissionTemp.hydraulicHoldHeat or 0,
            spec.debugData.transmissionTemp.hydraulicMovementHeat or 0,
            spec.debugData.transmissionTemp.totalCooling or 0,
            spec.debugData.transmissionTemp.radiatorCooling or 0,
            spec.debugData.transmissionTemp.speedCooling or 0,
            spec.debugData.transmissionTemp.convectionCooling or 0,
            spec.debugData.transmissionTemp.cvtSlipActive or 0,
            spec.debugData.transmissionTemp.cvtSlipLocked or 0,
            spec.debugData.transmissionTemp.extraTransmissionHeat or 0
        ), getTempColor(spec.transmissionTemperature), 0.95)
        addLine(transmissionTempLines, string.format(
            "Hyd mass hold/move: %.3f/%.3f | lub tr/hyd factor: %.3f/%.3f | extra heat: %.3f/%.3f | max: %.0f%%/%.0f%%",
            spec.debugData.transmissionTemp.hydraulicHoldMassRatio or 0,
            spec.debugData.transmissionTemp.hydraulicMovementMassRatio or 0,
            spec.debugData.transmissionTemp.transmissionLubricationHeatFactor or 0,
            spec.debugData.transmissionTemp.hydraulicLubricationHeatFactor or 0,
            spec.debugData.transmissionTemp.transmissionLubricationExtraHeat or 0,
            spec.debugData.transmissionTemp.hydraulicLubricationExtraHeat or 0,
            (spec.debugData.transmissionTemp.transmissionBadLubricationExtraHeat or 0) * 100,
            (tonumber(ADS_Config.THERMAL.HYDRAULIC.BAD_LUBRICATION_EXTRA_HEAT) or 0) * 100
        ), {0.75, 0.90, 1.0, 1}, 0.90)
    end

    local availableTorque = motor:getMotorAvailableTorque() or 0
    local motorPower = motor:getMotorRotSpeed() * (availableTorque - motor:getMotorExternalTorque()) * 1000
    local peakPowerHp = (motor.peakMotorPower or 0) * 1.36
    local lastRpm = motor:getLastModulatedMotorRpm()
    local maxRpm = math.max(motor.maxRpm or 1, 1)
    local rpmLoad = lastRpm / maxRpm
    local motorLoad = vehicle:getMotorLoadPercentage() or 0
    local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or motorLoad
    local avgDynamicMotorLoad = tonumber(spec.avgDynamicMotorLoad) or 0
    local currentSpeed = tonumber(vehicle:getLastSpeed()) or 0
    local avgSpeed = tonumber(spec.avgSpeed) or 0
    local avgAbsDiffAcc = tonumber(spec.avgAbsDiffAcc) or 0
    local acceleratorPedal = tonumber(motor.lastAcceleratorPedal or 0) or 0
    local brakePedal = tonumber(((spec.chassisBrakeState or {}).pedal) or 0) or 0
    local dynamicLoadDeltaPct = motorLoad > 0 and ((dynamicMotorLoad - motorLoad) / motorLoad) * 100 or 0
    local targetGear = (motor.targetGear or 0) * (motor.currentDirection or 1)
    local spec_CVTaddon = vehicle.spec_CVTaddon
    local draftMaxForce = tonumber(spec.activeDraftMaxForce) or 0
    local draftEffectiveForceCap = tonumber(spec.activeDraftEffectiveForceCap) or 0
    local effectiveCapPerHp = peakPowerHp > 0 and (draftEffectiveForceCap / peakPowerHp) or 0
    local drivetrainLines = {}
    addLine(drivetrainLines, string.format(
        "sp: %.1f (avg: %.1f) | ap: %.0f%% bp: %.0f%% | hp: %d/%d | ml/dml: %.0f/%.0f (+%.0f%%, ada: %.2f (avg: %.2f%%)) | rpm: %.0f%% | g: %d>%d(%d,%.2f) | max.f: %.2f, eff.c: %.2f | e/h: %.2f",
        currentSpeed,
        avgSpeed,
        math.max(acceleratorPedal * 100, 0),
        math.max(brakePedal * 100, 0),
        motorPower / 735.5,
        peakPowerHp,
        math.max(motorLoad * 100, 0),
        math.max(dynamicMotorLoad * 100, 0),
        dynamicLoadDeltaPct,
        avgAbsDiffAcc,
        math.max(avgDynamicMotorLoad * 100, 0),
        math.max(rpmLoad * 100, 0),
        motor.gear or 0,
        targetGear,
        motor.activeGearGroupIndex or 0,
        motor:getGearRatio() or 0,
        draftMaxForce,
        draftEffectiveForceCap,
        effectiveCapPerHp
    ), {1, 1, 1, 1}, 0.95)

    if hasActiveCVTAddon then
        addLine(drivetrainLines, string.format(
            "CA: damage: %.6f%% | wd: %s, cd: %s | wh: %s, ch: %s | hp: %s",
            tonumber(spec_CVTaddon.CVTdamage) or 0,
            tostring(spec_CVTaddon.forDBL_warndamage == 1),
            tostring(spec_CVTaddon.forDBL_critdamage == 1),
            tostring(spec_CVTaddon.forDBL_warnheat == 1),
            tostring(spec_CVTaddon.forDBL_critheat == 1),
            tostring(spec_CVTaddon.forDBL_highpressure == 1)
        ), {1, 0.92, 0.78, 1}, 0.95)
    end

    local batteryLines = {}
    local soc = spec.batterySoc or batteryDbg.soc or 0
    local ocvV = batteryDbg.ocvV or 0
    local termV = spec.batteryTerminalVoltageV or batteryDbg.batteryTerminalVoltageV or batteryDbg.batteryTerminalV or ocvV
    local systemV = spec.systemVoltageV or batteryDbg.systemVoltageVSmoothed or batteryDbg.systemVoltageV or termV
    local tempC = batteryDbg.batteryTempC or spec.batteryTempC or 0
    local targetC = batteryDbg.battTempTargetC or 0
    local iAlt = batteryDbg.iAltAvail or 0
    local iLoads = batteryDbg.iLoads or 0
    local iNet = batteryDbg.iNet or batteryDbg.iNetRaw or (iAlt - iLoads)
    local chargeAh = batteryDbg.chargeAh or spec.batteryChargeAh or 0

    addLine(batteryLines, string.format(
        "Voltage: sys %.2fV | term: %.2fV | ocv: %.1fV - Battery: %.1fA | %.2f Ah (%.1f%%) | Temp %.1fC -> %.1fC | acc %.3f | rint %.5f",
        systemV,
        termV,
        ocvV,
        iNet,
        chargeAh,
        asPercent(soc),
        tempC,
        targetC,
        batteryDbg.acceptK or 1,
        batteryDbg.rIntOhm or 0
    ), {0.9, 1.0, 0.9, 1}, 0.95)

    addLine(batteryLines, string.format(
        "Alternator: %.1fA (raw: %.1fA | k %.2f) - Loads: %.1fA (base: %.1fA | lights: %.1fA | cabFan: %.1fA | winHeat: %.1fA | pulse: %.1fA | crank: %.1fA)",
        iAlt,
        batteryDbg.iAltRaw or iAlt,
        batteryDbg.altFactor or 0,
        iLoads,
        batteryDbg.baseLoadA or 0,
        batteryDbg.lightsLoadA or 0,
        batteryDbg.cabFanA or 0,
        batteryDbg.winterHeaterA or 0,
        batteryDbg.peakPulseA or 0,
        batteryDbg.crankingLoadA or 0
    ), {0.85, 0.95, 1.0, 1}, 0.95)

    if (batteryDbg.externalConnected or 0) > 0 then
        addLine(batteryLines, string.format(
            "External: %s | bal %.1fA | com: %.1fA",
            tostring(batteryDbg.externalPartnerName or "-"),
            batteryDbg.externalBalanceCurrentA or 0,
            batteryDbg.externalCommonNetA or 0
        ), {0.85, 0.95, 1.0, 1}, 0.95)
    end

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

    local overviewSection = {title = "Overall", lines = overviewLines, showTitle = false}
    local cloggingSection = {title = "Clogging", lines = cloggingLines, showTitle = false}
    local sections = {
        {title = "", lines = fluidCapacityLines, showTitle = false, group = "consumables", groupTitle = "Consumables"},
        {title = "Engine Lub", lines = engineLubLines, group = "consumables"},
        {title = "Tran/Hyd Lub", lines = transmissionHydraulicLubLines, group = "consumables"},
        {title = "Fuel Filter", lines = fuelFilterLines, group = "consumables"},
        {title = "Coolant", lines = coolantLines, group = "consumables"},
        {title = "Battery Wear", lines = batteryConsumableLines, group = "consumables"},
        {title = "Engine Temp", lines = engineTempLines, group = "temperature", groupTitle = "Temperatures"}
    }
    local lubricationSectionInsertIndex = 4
    for _, lubricationSection in ipairs(lubricationPointSections) do
        table.insert(sections, lubricationSectionInsertIndex, lubricationSection)
        lubricationSectionInsertIndex = lubricationSectionInsertIndex + 1
    end
    local implementLines = {}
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
    end

    if showTransmissionSection then
        table.insert(sections, {title = string.format("Tran Temp (%s)", transmissionType), lines = transmissionTempLines, group = "temperature"})
    end

    table.insert(sections, {title = "Drivetrain", lines = drivetrainLines, showTitle = false, group = "drivetrain", groupTitle = "Drivetrain"})
    table.insert(sections, {title = "Battery", lines = batteryLines, showTitle = false, group = "electrical", groupTitle = "Electrical"})
    if isUnderService then
        table.insert(sections, {title = "Service Data", lines = serviceDataLines, showTitle = false, group = "service", groupTitle = "Service Data"})
    end
    if #breakdownEntries > 0 then
        table.insert(sections, {title = "Active Breakdowns", lines = breakdownLines, showTitle = false, group = "breakdowns", groupTitle = "Active Breakdowns"})
    end
    if #effectEntries > 0 then
        table.insert(sections, {title = "Active Effects", lines = effectLines, showTitle = false, group = "effects", groupTitle = "Active Effects"})
    end

    if #aiCruiseLines > 0 then
        table.insert(sections, {title = "AI Cruise Control", lines = aiCruiseLines, showTitle = false, group = "aiCruise", groupTitle = "AI Cruise Control"})
    end

    table.insert(sections, {title = "Implements", lines = implementLines, showTitle = false, group = "implements", groupTitle = "Implements"})

    local factorGapX = 0.00012
    local totalFactorHeight = factorContentLineCount * activeLineHeight

    local componentColumns = 6
    local componentGapX = factorGapX
    local componentMaxLines = 0
    for _, section in ipairs(componentSections) do
        componentMaxLines = math.max(componentMaxLines, #section.lines)
    end
    local totalComponentHeight = #componentSections > 0
        and (componentMaxLines + 1) * activeLineHeight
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
        totalSectionHeight = totalSectionHeight + #cloggingSection.lines * activeLineHeight + sectionGap
    end
    for _, entry in ipairs(sectionOrder) do
        if entry.group ~= nil then
            totalSectionHeight = totalSectionHeight + activeLineHeight
            if isSectionExpanded(entry.group.id) then
                for _, section in ipairs(entry.group.sections) do
                    totalSectionHeight = totalSectionHeight + math.max(#section.lines, 1) * activeLineHeight
                end
                totalSectionHeight = totalSectionHeight + sectionGap
            end
        else
            totalSectionHeight = totalSectionHeight + math.max(#entry.section.lines, 1) * activeLineHeight
        end
    end
    if #factorEntries > 0 then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("factors") then
            totalSectionHeight = totalSectionHeight + totalFactorHeight + sectionGap
        end
    end
    if #componentSections > 0 then
        totalSectionHeight = totalSectionHeight + activeLineHeight
        if isSectionExpanded("components") then
            totalSectionHeight = totalSectionHeight + totalComponentHeight + sectionGap
        end
    end

    local dynamicHeight = (panel.padding * 2) + activeHeaderSize + totalSectionHeight + 0.02

    local textStartX = panel.x + panel.padding
    local currentY = panel.y + dynamicHeight - panel.padding

    local vehicleTypeCategory = M.getVehicleTypeCategoryLabel(vehicle)
    local headerText = string.format("%s %s | Type/Category/ADS: %s", vehicle:getFullName(), tostring(spec.year), vehicleTypeCategory)
    queueText(textStartX, currentY, activeHeaderSize, headerText, {1, 1, 1, 1}, true)
    currentY = currentY - activeHeaderSize - activeLineHeight

    local function drawSection(section)
        local sectionLines = section.lines or {}
        local showTitle = section.showTitle ~= false
        if #sectionLines == 0 then
            if showTitle then
                queueText(textStartX, currentY, activeNormalSize, section.title .. ":", {1, 1, 1, 1}, false)
            end
            currentY = currentY - activeLineHeight
            return
        end

        local firstLine = sectionLines[1]
        local firstColor = firstLine.color or {1, 1, 1, 1}
        local firstSize = activeNormalSize * (firstLine.sizeScale or 1.0)
        local firstText = firstLine.text or ""
        if showTitle then
            firstText = section.title .. ": " .. firstText
        end
        queueText(textStartX, currentY, firstSize, firstText, firstColor, false)
        currentY = currentY - activeLineHeight

        for index = 2, #sectionLines do
            local line = sectionLines[index]
            local lineText = line.text or ""
            local lineColor = line.color or {1, 1, 1, 1}
            local lineSize = activeNormalSize * (line.sizeScale or 1.0)
            queueText(textStartX, currentY, lineSize, lineText, lineColor, false)
            currentY = currentY - activeLineHeight
        end
    end

    local function drawGroup(groupId, title, groupSections)
        registerButton(groupId, textStartX, currentY - activeLineHeight * 1.1, panel.width - panel.padding * 2, activeLineHeight * 1.3)
        queueText(textStartX, currentY, activeNormalSize, getToggleMarker(groupId) .. title .. ":", {1, 1, 1, 1}, true)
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

    if #factorEntries > 0 then
        registerButton("factors", textStartX, currentY - activeLineHeight * 1.1, panel.width - panel.padding * 2, activeLineHeight * 1.3)
        queueText(
            textStartX,
            currentY,
            activeNormalSize,
            getToggleMarker("factors") .. factorSectionTitle .. ":",
            {1, 1, 1, 1},
            true
        )
        currentY = currentY - activeLineHeight
        if isSectionExpanded("factors") then
            local factorGridWidth = panel.width - panel.padding * 2
            local factorColumnGap = 0.006
            local factorColumnWidth = (factorGridWidth - factorColumnGap * 3) / 4
            local factorLineSize = activeNormalSize * 0.88
            local factorBarWidth = 0.034
            local factorBarHeight = activeLineHeight * 0.25
            local factorBarLabelWidth = 0
            for _, entry in ipairs(factorEntries) do
                local label = string.format(
                    "%s %.3f",
                    tostring(entry.debugName or entry.id or "?"),
                    math.clamp(tonumber(entry.intensity) or 0, 0, 1)
                )
                factorBarLabelWidth = math.max(
                    factorBarLabelWidth,
                    getTextWidth(factorLineSize, label)
                )
            end
            local factorBarOffset = 0.002
                + factorBarLabelWidth
                + getTextWidth(factorLineSize, "    ")

            for columnIndex, columnDefinition in ipairs(factorColumnDefinitions) do
                local columnX = textStartX
                    + (columnIndex - 1) * (factorColumnWidth + factorColumnGap)
                local columnY = currentY

                for _, groupDefinition in ipairs(columnDefinition.groups) do
                    local groupEntries = factorsByGroup[groupDefinition.id] or {}
                    if #groupEntries > 0 then
                        queueText(
                            columnX,
                            columnY,
                            factorLineSize,
                            groupDefinition.label,
                            {0.82, 0.90, 1.0, 1},
                            true
                        )
                        columnY = columnY - activeLineHeight

                        for _, entry in ipairs(groupEntries) do
                            local intensity = math.clamp(tonumber(entry.intensity) or 0, 0, 1)
                            local isActive = intensity > 0.0001
                            local factorColor = entry.color or getFactorIntensityColor(intensity)
                            local formulaColor = isActive
                                and {0.82, 0.86, 0.92, 1}
                                or {0.34, 0.36, 0.40, 0.78}
                            local nameAndValue = string.format(
                                "%s %.3f",
                                tostring(entry.debugName or entry.id or "?"),
                                intensity
                            )
                            local barX = columnX + factorBarOffset
                            local barY = columnY - activeLineHeight * 0.56
                            local formulaX = barX + factorBarWidth + 0.002

                            queueText(
                                columnX + 0.002,
                                columnY,
                                factorLineSize,
                                nameAndValue,
                                factorColor,
                                false
                            )
                            queueRectangle(barX, barY, factorBarWidth, factorBarHeight, {0.13, 0.14, 0.17, 0.95})
                            if isActive then
                                queueRectangle(barX, barY, factorBarWidth * intensity, factorBarHeight, factorColor)
                            end
                            queueText(
                                formulaX,
                                columnY,
                                factorLineSize,
                                tostring(entry.diagnostic or ""),
                                formulaColor,
                                false
                            )
                            columnY = columnY - activeLineHeight
                        end
                    end
                end
            end

            currentY = currentY - totalFactorHeight
            currentY = currentY - sectionGap
        end
    end

    if #componentSections > 0 then
        registerButton("components", textStartX, currentY - activeLineHeight * 1.1, panel.width - panel.padding * 2, activeLineHeight * 1.3)
        queueText(textStartX, currentY, activeNormalSize, getToggleMarker("components") .. "Components:", {1, 1, 1, 1}, true)
        currentY = currentY - activeLineHeight
        if isSectionExpanded("components") then
            local gridStartX = textStartX
            local gridAvailableWidth = panel.width - panel.padding * 2
            local cardWidth = (gridAvailableWidth - (componentColumns - 1) * componentGapX) / componentColumns

            for col = 1, componentColumns do
                local section = componentSections[col]
                if section ~= nil then
                    local cardX = gridStartX + (col - 1) * (cardWidth + componentGapX)
                    queueText(cardX, currentY, activeNormalSize, section.title .. ":", {1, 1, 1, 1}, false)

                    local cardLineY = currentY - activeLineHeight
                    for _, line in ipairs(section.lines) do
                        queueText(
                            cardX,
                            cardLineY,
                            activeNormalSize * (line.sizeScale or 1.0),
                            line.text or "",
                            line.color or {1, 1, 1, 1},
                            false
                        )
                        cardLineY = cardLineY - activeLineHeight
                    end
                end
            end

            currentY = currentY - totalComponentHeight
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
