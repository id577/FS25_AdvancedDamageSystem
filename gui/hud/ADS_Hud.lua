ADS_Hud = {}
ADS_Hud.modDirectory = g_currentModDirectory
ADS_Hud.debugViewMode = ADS_Hud.debugViewMode or "default"
local ADS_Hud_mt = Class(ADS_Hud, HUDDisplay)

ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE = 64
ADS_Hud.ROUNDED_PANEL_CORNER_SIZE = 5
ADS_Hud.ROUNDED_PANEL_UV = {
    topLeft     = {  0,  0,  5,  5 },
    top         = {  5,  0, 54,  5 },
    topRight    = { 59,  0,  5,  5 },
    left        = {  0,  5,  5, 54 },
    center      = {  5,  5, 54, 54 },
    right       = { 59,  5,  5, 54 },
    bottomLeft  = {  0, 59,  5,  5 },
    bottom      = {  5, 59, 54,  5 },
    bottomRight = { 59, 59,  5,  5 }
}
ADS_Hud.COLOR_GAME_GREEN = {0.529, 0.706, 0, 1}
ADS_Hud.NOTIFICATION_GAMEPAD_CLOSE_BUTTON = 1

function ADS_Hud:new()
	local self = ADS_Hud:superClass().new(ADS_Hud_mt)
	self.vehicle = nil

    self.panelBackgroundRounded = self.modDirectory .. "gui/hud/panelRounded.dds"

    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "gui/hud/ads_dashboardHud.xml", "ads_DashboardHud")
    g_overlayManager:createOverlay("ads_DashboardHud.reliability", 0, 0, 0, 0)
    g_overlayManager:createOverlay("ads_DashboardHud.maintainability", 0, 0, 0, 0)

    self.indicators = {
        engine = {
            name = 'engine',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.engine", 0, 0, 0, 0),
            year = 1990
        },
        transmission = {
            name = 'transmission',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.transmission", 0, 0, 0, 0),
            year = 2000,
        },
        brakes = {
            name = 'brakes',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.brakes", 0, 0, 0, 0),
            year = 1980
        },
        battery = {
            name = 'battery',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.battery", 0, 0, 0, 0),
            year = 1950
        },
        coolant = {
            name = 'coolant',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.coolant", 0, 0, 0, 0),
            year = 1950
        },
        warning = {
            name = 'warning',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.warning", 0, 0, 0, 0),
            year = 1990
        },
        service = {
            name = 'service',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.service", 0, 0, 0, 0),
            year = 1970
        },
        oil = {
            name = 'oil',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.oil", 0, 0, 0, 0),
            year = 1950
        }
    }

    self.indicatorRuntime = {}
    self.indicatorSoundConfig = {
        engine =        { cooldownMs = 1800, sampleName = "warning" },
        transmission =  { cooldownMs = 1800, sampleName = "warning" },
        brakes =        { cooldownMs = 1800, sampleName = "warning" },
        battery =       { cooldownMs = 1800, sampleName = "warning" },
        coolant =       { cooldownMs = 1800, sampleName = "warning" },
        warning =       { cooldownMs = 1400, sampleName = "warning" },
        oil =           { cooldownMs = 1800, sampleName = "warning" }
    }

    self.engineTempText = {}
    self.motorLoadText = {}
    self.batteryVoltageText = {}
    self.tsTempText = {
        year = 1950
    }

    self.fuelConsoText = {}

    self.notificationPanel = {
        x = 0.40,
        y = 0.14,   
        width = 0.20,
        padding = 0.01,
        lineHeight = 0.016,
        titleLineHeight = 0.018,
        titleSpacing = 0.006,
        titleDividerHeight = 0.001,
        dividerSpacing = 0.003,
        bottomDividerSpacing = 2,
        persistentDurationMs = 60000,
        background = self.panelBackgroundRounded,
        dividerBackground = "dataS/menu/base/graph_pixel.dds",
        title = nil,
        text = nil,
        endTime = 0,
        isVisible = false,
        isPersistent = false,
        closeGlyphSize = 26,
        closeGlyphTextSpacing = 6
    }

    self.notificationCloseGlyph = nil
    self.notificationCloseGlyphInputMode = nil
    self.notificationMouseButtonDownLast = false
    self.notificationGamepadButtonDownLast = false

    self.activeVehicleDebugPanel = {
        x = 0.20,
        y = 0.0269,
        width = 0.60,
        padding = 0.01,
        lineHeight = 0.012,
        background = self.panelBackgroundRounded,
        isVisible = false
    }

    self.activeVehicleDebugCache = {
        refreshIntervalMs = 100,
        lastUpdateTime = -math.huge,
        vehicle = nil,
        background = nil,
        commands = nil
    }

    self.managerDebugPanel = {
        x = 0.766,
        y = 0.70,
        width = 0.22,
        padding = 0.01,
        lineHeight = 0.012,
        background = self.panelBackgroundRounded,
        isVisible = false
    }

    self.text = {
        headerSize = 0.014,
        normalSize = 0.010,
        color = {1, 1, 1, 1}
    }

    self.tempData = {}
    self.conditionData = {}

    return self
end

function ADS_Hud:setVisible(isVisible)
    self.activeVehicleDebugPanel.isVisible = isVisible
end

function ADS_Hud:setVehicle(vehicle)
    if self.vehicle ~= vehicle then
        self.indicatorRuntime = {}
        self.activeVehicleDebugCache.lastUpdateTime = -math.huge
        self.activeVehicleDebugCache.vehicle = nil
        self.activeVehicleDebugCache.background = nil
        self.activeVehicleDebugCache.commands = nil
    end

    self.vehicle = vehicle
end

function ADS_Hud:getIndicatorRuntimeState(indicatorId)
    if self.indicatorRuntime == nil then
        self.indicatorRuntime = {}
    end

    if self.indicatorRuntime[indicatorId] == nil then
        self.indicatorRuntime[indicatorId] = {
            isLit = false,
            soundPlayedForCurrentActivation = false,
            lastSoundTime = 0,
            severity = 0,
            lastSoundSeverity = 0,
            blinkStartTime = 0,
            blinkActive = false
        }
    end

    return self.indicatorRuntime[indicatorId]
end

function ADS_Hud:startIndicatorBlink(indicatorId)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
        return
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0

    runtimeState.blinkActive = true
    runtimeState.blinkStartTime = now
end

function ADS_Hud:applyIndicatorBlink(indicatorId, targetColor)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local colors = ADS_Breakdowns ~= nil and ADS_Breakdowns.COLORS or nil
    local vehicle = self.vehicle
    if runtimeState == nil or colors == nil or runtimeState.blinkActive ~= true then
        return targetColor
    end

    if vehicle == nil or vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
        return targetColor
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
    local blinkIntervalMs = 600
    local totalPhases = 4
    local elapsed = math.max(now - (runtimeState.blinkStartTime or 0), 0)
    local phaseIndex = math.floor(elapsed / blinkIntervalMs)

    if phaseIndex >= totalPhases then
        runtimeState.blinkActive = false
        return targetColor
    end

    if phaseIndex % 2 == 1 then
        return colors.DEFAULT
    end

    return targetColor
end

function ADS_Hud:tryPlayIndicatorActivationSound(indicatorId, runtimeState, severity)
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    local config = self.indicatorSoundConfig ~= nil and self.indicatorSoundConfig[indicatorId] or nil
    if config == nil then
        return false
    end

    if vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local samples = spec.samples
    if samples == nil then
        return false
    end

    local sampleName = config.sampleName
    local sample = sampleName ~= nil and samples[sampleName] or nil
    if sample == nil then
        return false
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
    local cooldownMs = math.max(tonumber(config.cooldownMs) or 0, 0)
    local elapsed = now - (runtimeState.lastSoundTime or 0)

    if runtimeState.soundPlayedForCurrentActivation and severity <= (runtimeState.lastSoundSeverity or 0) then
        return false
    end

    if elapsed < cooldownMs then
        return false
    end

    g_soundManager:playSample(sample)
    runtimeState.lastSoundTime = now
    runtimeState.soundPlayedForCurrentActivation = true
    runtimeState.lastSoundSeverity = severity or 0
    return true
end

function ADS_Hud:syncIndicatorActivation(indicatorId, shouldLight, targetColor)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local colors = ADS_Breakdowns ~= nil and ADS_Breakdowns.COLORS or nil
    local severity = 0

    if shouldLight and colors ~= nil then
        if targetColor == colors.CRITICAL then
            severity = 2
        elseif targetColor == colors.WARNING then
            severity = 1
        end
    end

    local wasLit = runtimeState.isLit == true
    local previousSeverity = runtimeState.severity or 0
    local turnedOn = shouldLight and not wasLit
    local turnedOff = not shouldLight and wasLit
    local escalatedToCritical = shouldLight and previousSeverity == 1 and severity == 2

    if turnedOn then
        runtimeState.isLit = true
        runtimeState.severity = severity
        if severity > 0 then
            self:startIndicatorBlink(indicatorId)
        end
        self:tryPlayIndicatorActivationSound(indicatorId, runtimeState, severity)
    elseif escalatedToCritical then
        runtimeState.isLit = true
        runtimeState.severity = severity
        if severity > 0 then
            self:startIndicatorBlink(indicatorId)
        end
        self:tryPlayIndicatorActivationSound(indicatorId, runtimeState, severity)
    elseif turnedOff then
        runtimeState.isLit = false
        runtimeState.severity = 0
        runtimeState.soundPlayedForCurrentActivation = false
        runtimeState.lastSoundSeverity = 0
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
    else
        runtimeState.isLit = shouldLight
        runtimeState.severity = severity
    end
end

function ADS_Hud:getVehicleTypeCategoryLabel(vehicle)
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
--                              DRAW
-- =====================================================================================

function ADS_Hud:draw()
    if g_currentMission == nil or not g_currentMission.hud.isVisible then
        return
    end

    self:updateNotificationMouseInput()

    -- manager debug panel temporarily disabled

    self:drawNotificationPanel()

    if ADS_Config.DEBUG and g_currentMission.isMasterUser and self.vehicle ~= nil and self.activeVehicleDebugPanel.isVisible then
        self:drawActiveVehicleHUD()
    end

    if self.vehicle ~= nil then
        self:drawThrottlePedalLimit()
        self:drawDashboard()
        self:drawFuelConsumption()
    end
end

function ADS_Hud:drawThrottlePedalLimit()
    local vehicle = self.vehicle
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.throttleAdjustmentModeActive ~= true then
        return
    end

    local value = math.clamp(tonumber(spec.acceleratorPedalLimit) or 1.0, 0.0, 1.0)
    local backgroundWidth = self:scalePixelToScreenWidth(10)
    local backgroundHeight = self:scalePixelToScreenHeight(166)
    local trackWidth = self:scalePixelToScreenWidth(4)
    local trackHeight = self:scalePixelToScreenHeight(160)
    local speedMeter = g_currentMission.hud.speedMeter
    local speedBg = speedMeter ~= nil and speedMeter.speedBg or nil
    local speedBgX = speedBg ~= nil and speedBg.x or (g_hudAnchorRight or 0.95)
    local speedBgY = speedBg ~= nil and speedBg.y or (g_hudAnchorBottom or 0.02)
    local speedBgHeight = speedBg ~= nil and speedBg.height or self:scalePixelToScreenHeight(232)
    local gapPixels = 17
    if AdvancedDamageSystem.hasCVTAddon(vehicle) then
        gapPixels = gapPixels + 70
    end
    local gap = self:scalePixelToScreenWidth(gapPixels)
    local backgroundX = speedBgX - gap - backgroundWidth
    local backgroundY = speedBgY + (speedBgHeight - backgroundHeight) * 0.5 - self:scalePixelToScreenHeight(10)
    local trackX = backgroundX + (backgroundWidth - trackWidth) * 0.5
    local trackY = backgroundY + (backgroundHeight - trackHeight) * 0.5

    drawFilledRect(backgroundX, backgroundY, backgroundWidth, backgroundHeight, 0, 0, 0, 0.3)
    drawFilledRect(trackX, trackY, trackWidth, trackHeight, 0, 0, 0, 1)

    local fillHeight = trackHeight * value
    if fillHeight > 0 then
        local activeColor = HUD ~= nil and HUD.COLOR ~= nil and HUD.COLOR.ACTIVE or ADS_Hud.COLOR_GAME_GREEN
        drawFilledRect(trackX, trackY, trackWidth, fillHeight, unpack(activeColor))
    end

    local tickHeight = self:scalePixelToScreenHeight(2)
    for _, fraction in ipairs({0.25, 0.5, 0.75}) do
        local tickY = trackY + trackHeight * fraction - tickHeight * 0.5
        drawFilledRect(trackX, tickY, trackWidth, tickHeight, 0, 0, 0, 0.55)
    end

    local textSize = self:scalePixelToScreenHeight(14)
    local textX = backgroundX + backgroundWidth * 0.5
    local textY = backgroundY + backgroundHeight + self:scalePixelToScreenHeight(5)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(1, 1, 1, 0.85)
    setTextBold(false)
    renderText(textX, textY, textSize, string.format("%d%%", math.floor(value * 100 + 0.5)))
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                              NOTIFICATION PANEL
-- =====================================================================================

function ADS_Hud.showNotification(text, durationMs, title, playSound)
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud:setNotification(text, durationMs, title, playSound)
    end
end

function ADS_Hud.hideNotification()
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud:clearNotification()
    end
end

function ADS_Hud:setNotification(text, durationMs, title, playSound)
    local panel = self.notificationPanel
    local normalizedText = tostring(text or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local normalizedTitle = tostring(title or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local parsedDurationMs = tonumber(durationMs)

    if normalizedText == "" then
        self:clearNotification()
        return
    end

    if normalizedTitle == "" then
        normalizedTitle = nil
    else
        normalizedTitle = utf8ToUpper(normalizedTitle)
    end

    panel.title = normalizedTitle
    panel.text = normalizedText
    panel.isPersistent = parsedDurationMs ~= nil and parsedDurationMs <= 0
    panel.endTime = panel.isPersistent
        and (g_time + math.max(panel.persistentDurationMs or 25000, 0))
        or (g_time + math.max(parsedDurationMs or 3000, 0))
    panel.isVisible = true

    if playSound and ADS_Main ~= nil and ADS_Main.samples ~= nil and ADS_Main.samples.notification2D ~= nil then
        g_soundManager:playSample(ADS_Main.samples.notification2D)
    end
end

function ADS_Hud:clearNotification()
    local panel = self.notificationPanel
    panel.title = nil
    panel.text = nil
    panel.endTime = 0
    panel.isVisible = false
    panel.isPersistent = false
end

function ADS_Hud:getNotificationGamepadState()
    if getNumOfGamepads == nil or getInputButton == nil then
        return false
    end

    local numGamepads = getNumOfGamepads()
    for gamepadId = 0, numGamepads - 1 do
        if getInputButton(ADS_Hud.NOTIFICATION_GAMEPAD_CLOSE_BUTTON, gamepadId) > 0 then
            return true
        end
    end

    return false
end

function ADS_Hud:updateNotificationMouseInput()
    local isMouseDown = Input.isMouseButtonPressed ~= nil and Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT)
    local isGamepadDown = self:getNotificationGamepadState()
    local isClosable = self:hasClosableNotification()

    if g_gui ~= nil and g_gui:getIsGuiVisible() then
        self.notificationMouseButtonDownLast = isMouseDown
        self.notificationGamepadButtonDownLast = isGamepadDown
        return
    end

    if isClosable and isMouseDown and not self.notificationMouseButtonDownLast then
        self:closePersistentNotification()
        self.notificationMouseButtonDownLast = true
        self.notificationGamepadButtonDownLast = isGamepadDown
        return
    end

    if isClosable and isGamepadDown and not self.notificationGamepadButtonDownLast then
        self:closePersistentNotification()
        self.notificationMouseButtonDownLast = isMouseDown
        self.notificationGamepadButtonDownLast = true
        return
    end

    self.notificationMouseButtonDownLast = isMouseDown
    self.notificationGamepadButtonDownLast = isGamepadDown
end

function ADS_Hud:hasClosableNotification()
    local panel = self.notificationPanel

    return panel ~= nil and panel.isVisible and panel.isPersistent
end

function ADS_Hud:closePersistentNotification()
    if not self:hasClosableNotification() then
        return false
    end

    self:clearNotification()

    return true
end

function ADS_Hud:wrapNotificationText(text, maxWidth, textSize)
    local words = {}
    for word in tostring(text or ""):gmatch("%S+") do
        table.insert(words, word)
    end

    local lines = {}
    local currentLine = ""

    for _, word in ipairs(words) do
        local candidate = currentLine == "" and word or (currentLine .. " " .. word)

        if currentLine == "" or getTextWidth(textSize, candidate) <= maxWidth then
            currentLine = candidate
        else
            table.insert(lines, currentLine)
            currentLine = word
        end
    end

    if currentLine ~= "" then
        table.insert(lines, currentLine)
    end

    if #lines == 0 then
        table.insert(lines, "")
    end

    return lines
end

function ADS_Hud:drawNotificationDivider(x, y, width, height, color)
    local snappedX = math.floor(x * g_screenWidth + 0.5) / g_screenWidth
    local snappedY = math.floor(y * g_screenHeight + 0.5) / g_screenHeight
    local snappedWidth = math.max(math.floor(width * g_screenWidth + 0.5) / g_screenWidth, 1 / g_screenWidth)
    local snappedHeight = math.max(math.floor(height * g_screenHeight + 0.5) / g_screenHeight, 1 / g_screenHeight)

    local overlay = Overlay.new(self.notificationPanel.dividerBackground, snappedX, snappedY, snappedWidth, snappedHeight)
    overlay:setColor(unpack(color))
    overlay:render()
end

function ADS_Hud:getNotificationCloseGlyph(glyphWidth, glyphHeight)
    if g_inputDisplayManager == nil or InputGlyphElement == nil or InputAction == nil or InputAction.ADS_CLOSE_NOTIFICATION == nil then
        return nil
    end

    if self.notificationCloseGlyph == nil then
        self.notificationCloseGlyph = InputGlyphElement.new(g_inputDisplayManager, glyphWidth, glyphHeight)
        self.notificationCloseGlyph:setKeyboardGlyphColor(ADS_Hud.COLOR_GAME_GREEN, {0, 0, 0, 0.8})
        self.notificationCloseGlyph:setButtonGlyphColor(ADS_Hud.COLOR_GAME_GREEN)
    elseif self.notificationCloseGlyph.baseWidth ~= glyphWidth or self.notificationCloseGlyph.baseHeight ~= glyphHeight then
        self.notificationCloseGlyph:delete()
        self.notificationCloseGlyph = InputGlyphElement.new(g_inputDisplayManager, glyphWidth, glyphHeight)
        self.notificationCloseGlyph:setKeyboardGlyphColor(ADS_Hud.COLOR_GAME_GREEN, {0, 0, 0, 0.8})
        self.notificationCloseGlyph:setButtonGlyphColor(ADS_Hud.COLOR_GAME_GREEN)
        self.notificationCloseGlyphInputMode = nil
    end

    local inputMode = g_inputBinding ~= nil and g_inputBinding:getInputHelpMode() or nil
    if self.notificationCloseGlyphInputMode ~= inputMode then
        self.notificationCloseGlyph:setAction(InputAction.ADS_CLOSE_NOTIFICATION, nil, nil, true)
        self.notificationCloseGlyphInputMode = inputMode
    end

    return self.notificationCloseGlyph
end

function ADS_Hud:snapScreenRect(x, y, width, height)
    local snappedX = math.floor(x * g_screenWidth + 0.5) / g_screenWidth
    local snappedY = math.floor(y * g_screenHeight + 0.5) / g_screenHeight
    local snappedWidth = math.max(math.floor(width * g_screenWidth + 0.5) / g_screenWidth, 1 / g_screenWidth)
    local snappedHeight = math.max(math.floor(height * g_screenHeight + 0.5) / g_screenHeight, 1 / g_screenHeight)

    return snappedX, snappedY, snappedWidth, snappedHeight
end

function ADS_Hud:renderPanelQuad(texturePath, x, y, width, height, color, uvs)
    if texturePath == nil or width <= 0 or height <= 0 then
        return
    end

    local overlay = Overlay.new(texturePath, x, y, width, height)
    if uvs ~= nil then
        overlay:setUVs(GuiUtils.getUVs(uvs, {ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE, ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE}))
    end

    overlay:setColor(color[1], color[2], color[3], color[4] or 1)
    overlay:render()
end

function ADS_Hud:drawPanelBackground(texturePath, x, y, width, height, color)
    local panelColor = color or {0, 0, 0, 0.7}
    if texturePath == nil then
        return
    end

    local panelX, panelY, panelWidth, panelHeight = self:snapScreenRect(x, y, width, height)
    local cornerWidth = math.min(
        math.floor(self:scalePixelToScreenWidth(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenWidth + 0.5) / g_screenWidth,
        panelWidth * 0.5
    )
    local cornerHeight = math.min(
        math.floor(self:scalePixelToScreenHeight(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenHeight + 0.5) / g_screenHeight,
        panelHeight * 0.5
    )
    local leftX = panelX
    local centerX = panelX + cornerWidth
    local rightX = panelX + panelWidth - cornerWidth
    local bottomY = panelY
    local centerY = panelY + cornerHeight
    local topY = panelY + panelHeight - cornerHeight
    local centerWidth = math.max(rightX - centerX, 0)
    local centerHeight = math.max(topY - centerY, 0)
    local uv = ADS_Hud.ROUNDED_PANEL_UV

    self:renderPanelQuad(texturePath, leftX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomLeft)
    self:renderPanelQuad(texturePath, centerX, bottomY, centerWidth, cornerHeight, panelColor, uv.bottom)
    self:renderPanelQuad(texturePath, rightX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomRight)

    self:renderPanelQuad(texturePath, leftX, centerY, cornerWidth, centerHeight, panelColor, uv.left)
    self:renderPanelQuad(texturePath, centerX, centerY, centerWidth, centerHeight, panelColor, uv.center)
    self:renderPanelQuad(texturePath, rightX, centerY, cornerWidth, centerHeight, panelColor, uv.right)

    self:renderPanelQuad(texturePath, leftX, topY, cornerWidth, cornerHeight, panelColor, uv.topLeft)
    self:renderPanelQuad(texturePath, centerX, topY, centerWidth, cornerHeight, panelColor, uv.top)
    self:renderPanelQuad(texturePath, rightX, topY, cornerWidth, cornerHeight, panelColor, uv.topRight)
end

function ADS_Hud:drawNotificationPanel()
    local panel = self.notificationPanel
    if panel == nil or not panel.isVisible or panel.text == nil then
        return
    end

    if g_time >= panel.endTime then
        self:clearNotification()
        return
    end

    local titleTextSize = self.text.headerSize
    local textSize = self.text.normalSize + 0.003
    local fullTextWidth = panel.width - panel.padding * 2
    local titleTextWidth = fullTextWidth
    local titleLines = {}

    if panel.title ~= nil then
        titleLines = self:wrapNotificationText(panel.title, titleTextWidth, titleTextSize)
    end

    local lines = self:wrapNotificationText(panel.text, fullTextWidth, textSize)
    local baseHeight = panel.padding * 2 + panel.lineHeight
    local hasTitle = #titleLines > 0
    local titleSpacing = hasTitle and panel.titleSpacing or 0
    local titleDividerHeight = hasTitle and panel.titleDividerHeight or 0
    local titleTextExtraSpacing = hasTitle and self:scalePixelToScreenHeight(10) or 0
    local dividerSpacing = hasTitle and (panel.dividerSpacing + self:scalePixelToScreenHeight(5)) or 0
    local bottomDividerTextSpacing = hasTitle and self:scalePixelToScreenHeight((panel.bottomDividerSpacing or 2) + 2) or 0
    local closeGlyphVisible = panel.isPersistent and hasTitle
    local closeGlyphWidth = closeGlyphVisible and self:scalePixelToScreenWidth(panel.closeGlyphSize or 18) or 0
    local closeGlyphHeight = closeGlyphVisible and self:scalePixelToScreenHeight(panel.closeGlyphSize or 18) or 0
    local topSectionHeight = hasTitle and (panel.padding + (#titleLines * panel.titleLineHeight) + dividerSpacing + titleDividerHeight) or 0
    local bottomSectionHeight = hasTitle and (topSectionHeight + dividerSpacing + bottomDividerTextSpacing) or 0
    local dynamicHeight = hasTitle
        and (panel.padding + (#titleLines * panel.titleLineHeight) + titleSpacing + titleTextExtraSpacing + (#lines * panel.lineHeight) + bottomSectionHeight)
        or (panel.padding * 2 + (#lines * panel.lineHeight))
    local anchorCenterY = panel.y + baseHeight * 0.5
    local panelY = anchorCenterY - dynamicHeight * 0.5

    self:drawPanelBackground(
        panel.background,
        panel.x,
        panelY,
        panel.width,
        dynamicHeight,
        {0, 0, 0, 0.72}
    )

    local centerX = panel.x + panel.width * 0.5
    local currentY = panelY + dynamicHeight - panel.padding

    if hasTitle then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
        setTextBold(true)
        setTextColor(unpack(ADS_Hud.COLOR_GAME_GREEN))

        for _, line in ipairs(titleLines) do
            renderText(centerX, currentY, titleTextSize, line)
            currentY = currentY - panel.titleLineHeight
        end

        local dividerWidth = panel.width - panel.padding * 2
        local dividerY = currentY - dividerSpacing - titleDividerHeight * 0.5
        self:drawNotificationDivider(panel.x + panel.padding, dividerY, dividerWidth, titleDividerHeight, ADS_Hud.COLOR_GAME_GREEN)

        currentY = currentY - panel.titleSpacing - titleTextExtraSpacing
    end

    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    setTextBold(false)
    setTextColor(1, 1, 1, 1)

    for _, line in ipairs(lines) do
        renderText(centerX, currentY, textSize, line)
        currentY = currentY - panel.lineHeight
    end

    if hasTitle then
        local dividerWidth = panel.width - panel.padding * 2
        local bottomDividerY = currentY - dividerSpacing - bottomDividerTextSpacing - titleDividerHeight * 0.5
        self:drawNotificationDivider(panel.x + panel.padding, bottomDividerY, dividerWidth, titleDividerHeight, ADS_Hud.COLOR_GAME_GREEN)

        if closeGlyphVisible then
            local glyph = self:getNotificationCloseGlyph(closeGlyphWidth, closeGlyphHeight)
            if glyph ~= nil then
                local glyphWidth = glyph:getGlyphWidth()
                local okText = "OK"
                local okTextSize = textSize
                local textSpacing = self:scalePixelToScreenWidth(panel.closeGlyphTextSpacing or 6)
                local okTextWidth = getTextWidth(okTextSize, okText)
                local glyphX = centerX - (glyphWidth + textSpacing + okTextWidth) * 0.5
                local glyphY = panelY + math.max((topSectionHeight - titleDividerHeight - closeGlyphHeight) * 0.5, 0)
                glyph:setPosition(glyphX, glyphY)
                glyph:draw()

                setTextAlignment(RenderText.ALIGN_LEFT)
                setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
                setTextBold(true)
                setTextColor(1, 1, 1, 0.95)
                renderText(glyphX + glyphWidth + textSpacing - self:scalePixelToScreenWidth(4), glyphY + closeGlyphHeight * 0.5 + self:scalePixelToScreenHeight(2), okTextSize, okText)
            end
        end
    end

    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

-- =====================================================================================
--                              DASHBOARD
-- =====================================================================================

function ADS_Hud:storeScaledValues()

    self.indicators.battery.offsetX, self.indicators.battery.offsetY = self:scalePixelValuesToScreenVector(23, -33)
    local batteryWidth, batteryHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.battery.icon:setDimension(batteryWidth, batteryHeight)

    self.indicators.oil.offsetX, self.indicators.oil.offsetY = self:scalePixelValuesToScreenVector(22, -30)
    local oilWidth, oilHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.oil.icon:setDimension(oilWidth, oilHeight)

    self.indicators.engine.offsetX, self.indicators.engine.offsetY = self:scalePixelValuesToScreenVector(-45, 10)
    local engineWidth, engineHeight = self:scalePixelValuesToScreenVector(16, 16)
    self.indicators.engine.icon:setDimension(engineWidth, engineHeight)

    self.indicators.transmission.offsetX, self.indicators.transmission.offsetY = self:scalePixelValuesToScreenVector(30, -13)
    local transmissionWidth, transmissionHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.transmission.icon:setDimension(transmissionWidth, transmissionHeight)

    self.indicators.brakes.offsetX, self.indicators.brakes.offsetY = self:scalePixelValuesToScreenVector(-45, -32)
    local brakesWidth, brakesHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.brakes.icon:setDimension(brakesWidth, brakesHeight)

    self.indicators.warning.offsetX, self.indicators.warning.offsetY = self:scalePixelValuesToScreenVector(25, 8)
    local warningWidth, warningHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.warning.icon:setDimension(warningWidth, warningHeight)

    self.indicators.coolant.offsetX, self.indicators.coolant.offsetY = self:scalePixelValuesToScreenVector(-10, 37)
    local coolantWidth, coolantHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.coolant.icon:setDimension(coolantWidth, coolantHeight)

    self.indicators.service.offsetX, self.indicators.service.offsetY = self:scalePixelValuesToScreenVector(-13, 39)
    local serviceWidth, serviceHeight = self:scalePixelValuesToScreenVector(27, 9)
    self.indicators.service.icon:setDimension(serviceWidth, serviceHeight)

    self.engineTempText.offsetX, self.engineTempText.offsetY = self:scalePixelValuesToScreenVector(0, 36)
	self.engineTempText.size = self:scalePixelToScreenHeight(9)

    self.motorLoadText.offsetX, self.motorLoadText.offsetY = self:scalePixelValuesToScreenVector(-39, 4)
	self.motorLoadText.size = self:scalePixelToScreenHeight(9)

    self.batteryVoltageText.offsetX, self.batteryVoltageText.offsetY = self:scalePixelValuesToScreenVector(37, 4)
	self.batteryVoltageText.size = self:scalePixelToScreenHeight(9)

    self.tsTempText.offsetX, self.tsTempText.offsetY = self:scalePixelValuesToScreenVector(38, 3)
	self.tsTempText.size = self:scalePixelToScreenHeight(8)

    self.fuelConsoText.offsetX, self.fuelConsoText.offsetY = self:scalePixelValuesToScreenVector(8, 1)
    self.fuelConsoText.size = self:scalePixelToScreenHeight(10)
end

function ADS_Hud:drawDashboard()
    if self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystem == nil or self.vehicle:getIsADSExcluded() then
        return
    end

    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_Breakdowns.COLORS
    local activeIndicators = spec.activeIndicators
    local hoursSinceMaintenance = vehicle:getHoursSinceLastMaintenance() or 0
    local maintenanceInterval = vehicle:getMaintenanceInterval() or 0
    local isServiceOverdue = maintenanceInterval > 0 and hoursSinceMaintenance > maintenanceInterval
    local function calculateIndicatorTargetColor(hudIndicatorId, mutateActiveState)
        local targetColor = colors.DEFAULT

        if vehicle:getMotorState() ~= 1 then
            local activeData = activeIndicators[hudIndicatorId]
            if activeData then
                local isActive = activeData.isActive
                local shouldBeOn = activeData.switchOn(vehicle)
                local shouldBeOff = activeData.switchOff(vehicle)

                if isActive and not shouldBeOff then
                    targetColor = activeData.color
                elseif shouldBeOn and not shouldBeOff then
                    if mutateActiveState then
                        activeData.isActive = true
                    end
                    targetColor = activeData.color
                elseif shouldBeOff and mutateActiveState then
                    activeData.isActive = false
                end
            end

            if AdvancedDamageSystem.hasCVTAddon(vehicle) then
                local spec_CVTaddon = vehicle.spec_CVTaddon

                if hudIndicatorId == self.indicators.warning.name and targetColor == colors.DEFAULT and (spec_CVTaddon.forDBL_warndamage == 1 or spec_CVTaddon.forDBL_warnheat == 1 or spec_CVTaddon.forDBL_highpressure == 1) then
                    targetColor = colors.WARNING
                end
                if hudIndicatorId == self.indicators.warning.name and targetColor == colors.WARNING and (spec_CVTaddon.forDBL_critdamage == 1 or spec_CVTaddon.forDBL_critheat == 1) then
                    targetColor = colors.CRITICAL
                end
            end

            local vehicleHasCVT = AdvancedDamageSystem.hasCVTTransmission(vehicle)
            local isNotHeated =
            (spec.engineTemperature < ADS_Config.WEAR.ENGINE_FACTOR_DATA.COLD_MOTOR_TEMP_THRESHOLD) or
            (vehicleHasCVT and not AdvancedDamageSystem.hasCVTAddon(vehicle) and spec.transmissionTemperature < ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA.COLD_TRANSMISSION_THRESHOLD) or
            (vehicleHasCVT and AdvancedDamageSystem.hasCVTAddon(vehicle) and spec.transmissionTemperature < 55)

            if hudIndicatorId == self.indicators.coolant.name and targetColor == colors.DEFAULT and isNotHeated then targetColor = colors.COOL
            elseif hudIndicatorId == self.indicators.coolant.name and targetColor == colors.DEFAULT and spec.engineTemperature > 99 and spec.engineTemperature < 110 then targetColor = colors.WARNING
            elseif hudIndicatorId == self.indicators.coolant.name and spec.engineTemperature > 110 then targetColor = colors.CRITICAL end
            if vehicleHasCVT and hudIndicatorId == self.indicators.coolant.name and targetColor == colors.DEFAULT and spec.transmissionTemperature > 99 and spec.transmissionTemperature < 110 then targetColor = colors.WARNING
            elseif vehicleHasCVT and hudIndicatorId == self.indicators.coolant.name and spec.transmissionTemperature > 110 then targetColor = colors.CRITICAL end

            if hudIndicatorId == self.indicators.service.name and isServiceOverdue then
                targetColor = colors.WARNING
            end

            if vehicle:getMotorState() == 2 or vehicle:getMotorState() == 3 then
                targetColor = colors.WARNING
            end
        else
            local activeData = activeIndicators[hudIndicatorId]
            if activeData and mutateActiveState then
                activeData.isActive = false
            end
        end

        return targetColor
    end

    local coolantTargetColor = calculateIndicatorTargetColor(self.indicators.coolant.name, false)
    local coolantSlotVisible = not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        and self.indicators.coolant.year < spec.year
    local serviceVisible = vehicle:getMotorState() ~= 1
        and isServiceOverdue
        and self.indicators.service.year < spec.year
        and coolantSlotVisible
        and coolantTargetColor == colors.DEFAULT

    g_currentMission.hud.speedMeter.speedTextSize = self:scalePixelToScreenHeight(43)
    local speedBgX, speedBgY = g_currentMission.hud.speedMeter.speedBg:getPosition()
    local posX = speedBgX + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetX
    local posY = speedBgY + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetY

    for hudIndicatorId, hudIndicatorData in pairs(self.indicators) do
        local icon = hudIndicatorData.icon
        local targetColor = calculateIndicatorTargetColor(hudIndicatorId, true)
        local isIndicatorVisible = true

        icon:setPosition(posX + hudIndicatorData.offsetX, posY + hudIndicatorData.offsetY)
        if (hudIndicatorId == self.indicators.coolant.name
            and AdvancedDamageSystem.getIsElectricVehicle(vehicle))
            or hudIndicatorId == self.indicators.oil.name
            or hudIndicatorId == self.indicators.transmission.name then
            isIndicatorVisible = false
        else
            if vehicle:getLastSpeed() >= 99.9 then
                if  hudIndicatorId == self.indicators.brakes.name or 
                    hudIndicatorId == self.indicators.engine.name or
                    hudIndicatorId == self.indicators.warning.name or
                    hudIndicatorId == self.indicators.battery.name then
                        isIndicatorVisible = false
                else
                    isIndicatorVisible = hudIndicatorData.year < spec.year
                end
            else
                isIndicatorVisible = hudIndicatorData.year < spec.year
            end
        end

        if hudIndicatorId == self.indicators.coolant.name and serviceVisible then
            isIndicatorVisible = false
        elseif hudIndicatorId == self.indicators.service.name then
            isIndicatorVisible = serviceVisible
        end

        icon:setVisible(isIndicatorVisible)

        local isAudibleIndicator = hudIndicatorId ~= self.indicators.service.name
            and targetColor ~= colors.DEFAULT
            and targetColor ~= colors.COOL
        local shouldActivateIndicator = isIndicatorVisible and isAudibleIndicator
        self:syncIndicatorActivation(hudIndicatorId, shouldActivateIndicator, targetColor)

        local displayColor = self:applyIndicatorBlink(hudIndicatorId, targetColor)
        icon:setColor(unpack(displayColor))
        icon:render()
    end

    local engineTemp, transTemp, systemVoltageV = spec.engineTemperature, spec.transmissionTemperature, spec.systemVoltageV
    local motorLoad = math.min(spec.dynamicMotorLoad or spec._smoothedMotorLoad or 0, 1)

    local tempSign = "°C"
    local voltageSing = "V"

    if g_gameSettings:getValue(GameSettings.SETTING.USE_FAHRENHEIT) then
        engineTemp = engineTemp * 1.8 + 32
        transTemp = transTemp * 1.8 + 32
        tempSign = "°F"
    end

    local tempText = ""
    if AdvancedDamageSystem.hasCVTTransmission(vehicle) then
        tempText = string.format("%.0f%s | %.0f%s" , engineTemp, tempSign, transTemp, tempSign)
    else
        tempText = string.format("%.1f%s", engineTemp, tempSign)
    end

    local batteryVoltageText = string.format("%.1f%s", systemVoltageV, voltageSing)
    local motorText = string.format("%.0f%%", math.max(motorLoad * 100, 0))

    local batteryVoltageTextColor = {1, 1, 1, 1}
    if systemVoltageV < 12 then
        batteryVoltageTextColor = colors.WARNING
    end

    local motorLoadTextColor = {1, 1, 1, 1}
    if motorLoad > ADS_Config.WEAR.ENGINE_FACTOR_DATA.MOTOR_OVERLOADED_THRESHOLD then
        motorLoadTextColor = colors.WARNING
    end

    if not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        setTextColor(1, 1, 1, 1)
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
        setTextBold(true)
        renderText(posX + self.engineTempText.offsetX, posY + self.engineTempText.offsetY, self.engineTempText.size, tempText)
        if vehicle:getLastSpeed() < 100 then
            setTextColor(motorLoadTextColor[1], motorLoadTextColor[2], motorLoadTextColor[3], motorLoadTextColor[4])
            renderText(posX + self.motorLoadText.offsetX, posY + self.motorLoadText.offsetY, self.motorLoadText.size, motorText)
            setTextColor(batteryVoltageTextColor[1], batteryVoltageTextColor[2], batteryVoltageTextColor[3], batteryVoltageTextColor[4])
            renderText(posX + self.batteryVoltageText.offsetX, posY + self.batteryVoltageText.offsetY, self.batteryVoltageText.size, batteryVoltageText)
        end
    end

    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(false)
end

-- =====================================================================================
--                          FUEL CONSUMPTION HUD
-- =====================================================================================

function ADS_Hud:drawFuelConsumption()
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or vehicle.spec_motorized == nil then
        return
    end
    local sm = g_currentMission.hud.speedMeter
    if sm == nil or sm.fuelIcon == nil then
        return
    end

    local fuelLevel, fuelCapacity, fuelType = SpeedMeterDisplay.getVehicleFuelLevelAndCapacity(vehicle)
    if fuelCapacity == nil or fuelCapacity <= 0 then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local consumption = 0
    if vehicle:getIsMotorStarted() then
        if vehicle:getIsADSExcluded() then
            consumption = vehicle.spec_motorized.lastFuelUsageDisplay or vehicle.spec_motorized.lastFuelUsage or 0
        else
            consumption = spec.fuelUsage or 0
        end
    end

    local isElectric  = (fuelType == FillType.ELECTRICCHARGE)
    local unit        = isElectric and "kW" or "L/h"

    local fuelIconX, fuelIconY = sm.fuelIcon:getPosition()
    local fuelIconW = sm.fuelIcon.width or 0
    local centerX = fuelIconX + fuelIconW * 0.5
    local textY   = fuelIconY + self.fuelConsoText.offsetY

    local valueStr = string.format("%.1f", consumption)
    local gap = 0.002

    setTextBold(true)
    local valueWidth = getTextWidth(self.fuelConsoText.size, valueStr)
    local unitWidth  = getTextWidth(self.fuelConsoText.size, unit)
    local totalWidth = valueWidth + gap + unitWidth
    local startX = centerX - totalWidth * 0.5

    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    setTextAlignment(RenderText.ALIGN_LEFT)

    setTextColor(1, 0.4287, 0.0006, 1)
    renderText(startX, textY, self.fuelConsoText.size, valueStr)

    setTextColor(1, 1, 1, 1)
    renderText(startX + valueWidth + gap, textY, self.fuelConsoText.size, unit)

    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

-- =====================================================================================
--                              DEBAG HUD ACTIVE
-- =====================================================================================

function ADS_Hud:renderActiveVehicleDebugCache(cache)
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

function ADS_Hud:drawActiveVehicleHUD()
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
        self:renderActiveVehicleDebugCache(cache)
        return
    end

    local panel = self.activeVehicleDebugPanel
    local textSettings = self.text
    local fontStep = 0.0
    local activeFontSize = (textSettings.normalSize + fontStep) * 0.82
    local activeHeaderSize = activeFontSize
    local activeNormalSize = activeFontSize
    local activeLineHeight = panel.lineHeight + fontStep
    local sectionGap = activeLineHeight * 0.65

    local queuedCommands = {}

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

    local function buildPendingSystemTransitionEntries(startMap, targetMap, currentValueGetter, formatter)
        local entries = {}
        startMap = startMap or {}
        targetMap = targetMap or {}

        for systemKey, startValue in pairs(startMap) do
            local targetValue = targetMap[systemKey]
            if targetValue ~= nil then
                local currentValue = currentValueGetter(systemKey)
                table.insert(entries, string.format(
                    "%s: %s->%s (cur %s)",
                    tostring(systemKey),
                    formatter(startValue),
                    formatter(targetValue),
                    formatter(currentValue)
                ))
            end
        end

        table.sort(entries)
        return entries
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

    local function getConditionFactorColor(value)
        local v = math.max(value or 0, 0)
        local green = {0.72, 1.0, 0.72, 1}
        local yellow = {1.0, 1.0, 0.62, 1}
        local red = {1.0, 0.62, 0.62, 1}

        if v <= 0.01 then
            local t = math.max(math.min(v / 0.01, 1), 0)
            return {
                green[1] + (yellow[1] - green[1]) * t,
                green[2] + (yellow[2] - green[2]) * t,
                green[3] + (yellow[3] - green[3]) * t,
                1
            }
        end

        local t = math.max(math.min((v - 0.01) / 0.01, 1), 0)
        return {
            yellow[1] + (red[1] - yellow[1]) * t,
            yellow[2] + (red[2] - yellow[2]) * t,
            yellow[3] + (red[3] - yellow[3]) * t,
            1
        }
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

    local bcw = ADS_Config.WEAR.BASE_SYSTEMS_WEAR

    local function asPercent(value)
        return (value or 0) * 100
    end

    local function formatAppliedMultiplier(value)
        local formatted = string.format("%.2f", tonumber(value) or 0)
        formatted = formatted:gsub("(%..-)0+$", "%1")
        formatted = formatted:gsub("%.$", "")
        return "x" .. formatted
    end

    local function getSystemCondition(systemKey)
        local systemData = spec.systems and spec.systems[systemKey]
        if type(systemData) == "table" then
            return systemData.condition or 0
        end
        return systemData or 0
    end

    local function getSystemStress(systemKey)
        local systemData = spec.systems and spec.systems[systemKey]
        if type(systemData) == "table" then
            return systemData.stress or 0
        end
        return 0
    end

    local function isSystemEnabled(systemKey)
        local systemData = spec.systems and spec.systems[systemKey]
        if type(systemData) == "table" then
            return systemData.enabled ~= false
        end
        return true
    end

    local engineDbg = spec.debugData.engine or {}
    local transmissionDbg = spec.debugData.transmission or {}
    local hydraulicsDbg = spec.debugData.hydraulics or {}
    local coolingDbg = spec.debugData.cooling or {}
    local electricalDbg = spec.debugData.electrical or {}
    local chassisDbg = spec.debugData.chassis or {}
    local fuelDbg = spec.debugData.fuel or {}
    local workprocessDbg = spec.debugData.workprocess or {}
    local batteryDbg = spec.debugData.battery or {}

    local overviewLines = {}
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
    local factorStatsOperatingHours = 0
    local currentOperatingSeconds = 0
    if vehicle.getOperatingTime ~= nil then
        currentOperatingSeconds = math.floor((tonumber(vehicle:getOperatingTime()) or 0) / 1000)
    end
    if type(spec.factorStats) == "table" then
        for _, stats in pairs(spec.factorStats) do
            if type(stats) == "table" and tonumber(stats.operatingHours) ~= nil then
                factorStatsOperatingHours = tonumber(stats.operatingHours) or 0
                break
            end
        end
    end
    addLine(overviewLines, string.format(
        "op.sec: %ds (real: %ds) | start.op.h: %.1fh | condition: %.2f%% | rel: %.2f%% | mnt: %.2f%% | wf: %.3f | roof: %s | lube: %.2f%% | paint: %.2f%%",
        currentOperatingSeconds,
        math.floor((tonumber(spec.realOperatingTime) or 0) / 1000),
        factorStatsOperatingHours,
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

    addLine(overviewLines, string.format(
        "Clogging: Dirt %.2f%% | Rad: %.2f%% (%s) | field: %s, dust: %s, derbis: %s, wtf: %.3f",
        asPercent(dirtLevel),
        asPercent(radiatorClogging),
        formatAppliedMultiplier(radiatorMultiplier),
        tostring(cloggingIsOnField),
        tostring(cloggingHasDust),
        tostring(cloggingHasDebris),
        cloggingWetnessFactor
    ), {1, 1, 1, 1}, 0.95)

    local engineMaxFactor = math.max(
        engineDbg.motorLoadFactor or 0,
        engineDbg.airSupplyFactor or 0,
        engineDbg.motorLubricationFactor or 0,
        engineDbg.coldMotorFactor or 0,
        engineDbg.hotMotorFactor or 0
    ) * bcw
    local transmissionMaxFactor = math.max(
        transmissionDbg.transmissionLubricationFactor or 0,
        transmissionDbg.pullOverloadFactor or 0,
        transmissionDbg.heavyTrailerFactor or 0,
        transmissionDbg.luggingFactor or 0,
        transmissionDbg.wheelSlipFactor or 0,
        transmissionDbg.coldTransFactor or transmissionDbg.coldMotorFactor or 0,
        transmissionDbg.hotTransFactor or 0
    ) * bcw
    local hydraulicsMaxFactor = math.max(
        hydraulicsDbg.hydraulicLubricationFactor or 0,
        hydraulicsDbg.lubricationFactor or 0,
        hydraulicsDbg.heavyLiftFactor or 0,
        hydraulicsDbg.operatingFactor or 0,
        hydraulicsDbg.vibFactor or 0,
        hydraulicsDbg.coldOilFactor or 0,
        hydraulicsDbg.sharpAngleFactor or 0
    ) * bcw
    local coolingMaxFactor = math.max(
        coolingDbg.coolantQualityFactor or 0,
        coolingDbg.highCoolingFactor or 0,
        coolingDbg.overheatFactor or 0,
        coolingDbg.coldShockFactor or 0
    ) * bcw
    local electricalMaxFactor = math.max(
        electricalDbg.weatherExposureFactor or 0,
        electricalDbg.lightsFactor or 0,
        electricalDbg.crankingStressFactor or 0,
        electricalDbg.overheatFactor or 0,
        electricalDbg.vibFactor or 0
    ) * bcw
    local chassisMaxFactor = math.max(
        chassisDbg.lubricationFactor or 0,
        chassisDbg.vibFactor or 0,
        chassisDbg.steerLoadFactor or 0,
        chassisDbg.brakeMassFactor or 0
    ) * bcw
    local fuelMaxFactor = math.max(
        fuelDbg.fuelFilterFactor or 0,
        fuelDbg.lowFuelStarvationFactor or 0,
        fuelDbg.coldFuelFactor or 0,
        fuelDbg.idleDepositFactor or 0,
        fuelDbg.highPressureFactor or 0
    ) * bcw
    local workprocessMaxFactor = math.max(
        workprocessDbg.wetCropFactor or 0,
        workprocessDbg.lubricationFactor or 0
    ) * bcw

    local factorStats = {}
    for rawSystemKey, rawStats in pairs(spec.factorStats or {}) do
        if type(rawStats) == "table" then
            factorStats[string.lower(tostring(rawSystemKey))] = rawStats
        end
    end

    local function getAccumulatedStat(systemKey, statKey)
        local stats = factorStats[string.lower(tostring(systemKey))]
        if type(stats) ~= "table" then
            return 0
        end
        return tonumber(stats[statKey]) or 0
    end

    local function formatFactorLine(systemKey, shortName, factorValue, statKey, extraInfo, systemStressMultiplier)
        local currentPct = asPercent((factorValue or 0) * bcw)
        local conditionSum = getAccumulatedStat(systemKey, statKey)
        local sumPct = asPercent(conditionSum)
        local stressPct = asPercent(conditionSum * (systemStressMultiplier or 1))
        local extraText = ""
        if extraInfo ~= nil and tostring(extraInfo) ~= "" then
            extraText = " (" .. tostring(extraInfo) .. ")"
        end
        return string.format("%s: %.2f | %.2f | %.2f%s", shortName, currentPct, sumPct, stressPct, extraText)
    end

    local avgTireGroundFrictionCoeff = tonumber(spec.avgTireGroundFrictionCoeff or 0) or 0

    local function buildSystemLines(systemKey, dbg, maxFactor, factorEntries)
        local lines = {}
        local systemStressMultiplier = tonumber(ADS_Config.WEAR.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey]) or 1
        addLine(lines, string.format(
            "C: %.1f (-%.2f)",
            asPercent(getSystemCondition(systemKey)),
            asPercent((dbg.totalWearRate or 0) * bcw)
        ), getConditionFactorColor(maxFactor), "systemDetail")
        addLine(lines, string.format(
            "S: %.2f (+%.2f) t: %.2f | a: %.2f",
            asPercent(getSystemStress(systemKey)),
            asPercent(dbg.instantStressRate or 0),
            asPercent(getAccumulatedStat(systemKey, "stress")),
            asPercent(dbg._avgStress or 0)
        ), {1, 1, 1, 1}, "systemDetail")

        addLine(lines, string.format(
            "B: %.2f | %.2f",
            asPercent(dbg.breakdownProbability or 0),
            asPercent(dbg.critBreakdownProbability or 0)
        ), {1, 0.82, 0.82, 1}, "systemDetail")

        for _, entry in ipairs(factorEntries) do
            addLine(
                lines,
                formatFactorLine(systemKey, entry.shortName, entry.value, entry.statKey, entry.extraInfo, systemStressMultiplier),
                {0.92, 0.96, 1.0, 1},
                "systemDetail"
            )
        end

        return lines
    end

    local engineLines = buildSystemLines("engine", engineDbg, engineMaxFactor, {
        { shortName = "molf", statKey = "molf", value = engineDbg.motorLubricationFactor or 0, extraInfo = string.format("lvl: %.1f%%", asPercent(engineDbg.engineLubricationLevel or spec.engineLubricationLevel or 0)) },
        { shortName = "mlf", statKey = "mlf", value = engineDbg.motorLoadFactor or 0, extraInfo = string.format("eff/ml: %.2f", engineDbg.effectiveMotorLoadRatio or 1.0) },
        { shortName = "lf", statKey = "lf", value = engineDbg.luggingFactor or 0 },
        { shortName = "asf", statKey = "asf", value = engineDbg.airSupplyFactor or 0, extraInfo = string.format("supply: %.1f%%", asPercent(engineDbg.engineAirSupplyLevel or spec.engineAirSupplyLevel or 0)) },
        { shortName = "cmf", statKey = "cmf", value = engineDbg.coldMotorFactor or 0 },
        { shortName = "hmf", statKey = "hmf", value = engineDbg.hotMotorFactor or 0 }
    })

    local transmissionLines = buildSystemLines("transmission", transmissionDbg, transmissionMaxFactor, {
        { shortName = "tlf", statKey = "tlf", value = transmissionDbg.transmissionLubricationFactor or 0, extraInfo = string.format("lvl: %.1f%% c/m: %.3f/%.1f", asPercent(transmissionDbg.transmissionHydraulicLubricationLevel or spec.transmissionHydraulicLubricationLevel or 0), transmissionDbg.lubricationCurveFactor or 0, transmissionDbg.lubricationMultiplier or 0) },
        { shortName = "pof", statKey = "pof", value = transmissionDbg.pullOverloadFactor or 0, extraInfo = string.format("%.1f->%.1f", transmissionDbg.pullOverloadTimer or 0, transmissionDbg.pullOverloadTimerMin or 0) },
        { shortName = "htf", statKey = "htf", value = transmissionDbg.heavyTrailerFactor or 0, extraInfo = string.format("hp/%s: %.1f", transmissionDbg.heavyTrailerMassBasis or "trailer", transmissionDbg.heavyTrailerMassRatio or 0) },
        { shortName = "lf", statKey = "lf", value = transmissionDbg.luggingFactor or 0 },
        { shortName = "wsf", statKey = "wsf", value = transmissionDbg.wheelSlipFactor or transmissionDbg.wheelSleepFactor or 0, extraInfo = string.format("s: %.1f c: %.2f", asPercent(spec.wheelSlipIntensity or 0), avgTireGroundFrictionCoeff) },
        { shortName = "ctf", statKey = "ctf", value = (transmissionDbg.coldTransFactor or transmissionDbg.coldMotorFactor) or 0 },
        { shortName = "hotf", statKey = "hotf", value = transmissionDbg.hotTransFactor or 0 }
    })

    local hydraulicsLines = buildSystemLines("hydraulics", hydraulicsDbg, hydraulicsMaxFactor, {
        { shortName = "hylf", statKey = "hylf", value = hydraulicsDbg.hydraulicLubricationFactor or 0, extraInfo = string.format("lvl: %.1f%% c/m: %.3f/%.1f", asPercent(hydraulicsDbg.transmissionHydraulicLubricationLevel or spec.transmissionHydraulicLubricationLevel or 0), hydraulicsDbg.lubricationCurveFactor or 0, hydraulicsDbg.lubricationMultiplier or 0) },
        { shortName = "lubf", statKey = "lubf", value = hydraulicsDbg.lubricationFactor or 0, extraInfo = string.format("grease: %.1f%%", asPercent(hydraulicsDbg.greaseLubricationLevel or 1)) },
        { shortName = "hlf", statKey = "hlf", value = hydraulicsDbg.heavyLiftFactor or 0, extraInfo = string.format("mr: %.2f", asPercent(hydraulicsDbg.heavyLiftMassRatio or 0)) },
        { shortName = "of", statKey = "of", value = hydraulicsDbg.operatingFactor or 0, extraInfo = string.format("om: %.2f t: %ds", hydraulicsDbg.operatingMassRatio or 0, math.floor(((hydraulicsDbg.operatingTimer or 0) / 1000) + 0.0001)) },
        { shortName = "vf", statKey = "vf", value = hydraulicsDbg.vibFactor or 0, extraInfo = string.format("r/s: %.2f / %.2f", asPercent(hydraulicsDbg.vibRaw or 0), asPercent(hydraulicsDbg.vibSignal or 0)) },
        { shortName = "cof", statKey = "cof", value = hydraulicsDbg.coldOilFactor or 0 },
        { shortName = "saf", statKey = "saf", value = hydraulicsDbg.sharpAngleFactor or 0, extraInfo = string.format("%.1f deg", hydraulicsDbg.ptoSharpAngleDeg or 0) }
    })

    local coolingLines = buildSystemLines("cooling", coolingDbg, coolingMaxFactor, {
        { shortName = "cqf", statKey = "cqf", value = coolingDbg.coolantQualityFactor or 0, extraInfo = string.format("qlt: %.1f%% q: %.3f", asPercent(coolingDbg.coolantQuality or 1), coolingDbg.coolantQualityCurveFactor or 0) },
        { shortName = "hcf", statKey = "hcf", value = coolingDbg.highCoolingFactor or 0, extraInfo = string.format("ts: %.1f", asPercent(spec.thermostatState or 0)) },
        { shortName = "ohf", statKey = "ohf", value = coolingDbg.overheatFactor or 0 },
        { shortName = "csf", statKey = "csf", value = coolingDbg.coldShockFactor or 0 }
    })

    local electricalLines = buildSystemLines("electrical", electricalDbg, electricalMaxFactor, {
        { shortName = "wef", statKey = "wef", value = electricalDbg.weatherExposureFactor or 0 },
        { shortName = "ltf", statKey = "ltf", value = electricalDbg.lightsFactor or 0 },
        { shortName = "crf", statKey = "crf", value = electricalDbg.crankingStressFactor or 0, extraInfo = string.format("c: %s, t: %ds", tostring(spec.isCranking ~= nil and spec.isCranking == true), math.floor(((electricalDbg.crankingTimer or 0) / 1000) + 0.0001)) },
        { shortName = "ohf", statKey = "ohf", value = electricalDbg.overheatFactor or 0 },
        { shortName = "vf", statKey = "vf", value = electricalDbg.vibFactor or 0, extraInfo = string.format("r/s: %.2f / %.2f", asPercent(electricalDbg.vibRaw or 0), asPercent(electricalDbg.vibSignal or 0)) }
    })

    local chassisLines = buildSystemLines("chassis", chassisDbg, chassisMaxFactor, {
        { shortName = "lubf", statKey = "lubf", value = chassisDbg.lubricationFactor or 0, extraInfo = string.format("lvl: %.1f%%", asPercent(chassisDbg.lubricationLevel or spec.consumables.chassisLubrication.level or 1)) },
        { shortName = "vf", statKey = "vf", value = chassisDbg.vibFactor or 0, extraInfo = string.format("r/s: %.2f / %.2f", asPercent(chassisDbg.vibRaw or 0), asPercent(chassisDbg.vibSignal or 0)) },
        { shortName = "slf", statKey = "slf", value = chassisDbg.steerLoadFactor or 0, extraInfo = string.format("lowSp: %.2f c: %.2f m: %s", tonumber(chassisDbg.steerLowSpeedFactor or 0) or 0, tonumber(chassisDbg.steerGroundFrictionCoeff or 0) or 0, tostring(chassisDbg.steerMoving == true)) },
        { shortName = "bmf", statKey = "bmf", value = chassisDbg.brakeMassFactor or 0, extraInfo = string.format("hp/%s: %.1f", chassisDbg.brakeMassBasis or "trailer", chassisDbg.brakeMassRatio or 0) }
    })

    local fuelLines = buildSystemLines("fuel", fuelDbg, fuelMaxFactor, {
        { shortName = "fff", statKey = "fff", value = fuelDbg.fuelFilterFactor or 0, extraInfo = string.format("clg: %.1f%% q: %.3f", asPercent(fuelDbg.fuelFilterClogging or 0), fuelDbg.fuelFilterCurveFactor or 0) },
        { shortName = "lff", statKey = "lff", value = fuelDbg.lowFuelStarvationFactor or 0, extraInfo = string.format("lvl: %.2f", asPercent(fuelDbg.fuelLevel or 0)) },
        { shortName = "cff", statKey = "cff", value = fuelDbg.coldFuelFactor or 0, extraInfo = string.format("ft: %.1f C", fuelDbg.fuelTemperature or 0) },
        { shortName = "idf", statKey = "idf", value = fuelDbg.idleDepositFactor or 0, extraInfo = string.format("t: %.0fs", fuelDbg.idleTimer or 0) },
        { shortName = "hpf", statKey = "hpf", value = fuelDbg.highPressureFactor or 0, extraInfo = string.format("r: %.3f", fuelDbg.currentFuelUsageRatio or 0) }
    })

    local workprocessLines = buildSystemLines("workprocess", workprocessDbg, workprocessMaxFactor, {
        { shortName = "wcf", statKey = "wcf", value = workprocessDbg.wetCropFactor or 0 },
        { shortName = "lubf", statKey = "lubf", value = workprocessDbg.lubricationFactor or 0, extraInfo = string.format("lvl: %.1f%%", asPercent(workprocessDbg.lubricationLevel or spec.consumables.workUnitLubrication.level or 1)) }
    })

    local factorEntries = ADS_Factors ~= nil and ADS_Factors.getDisplayEntries ~= nil
        and ADS_Factors.getDisplayEntries(vehicle)
        or {}
    local factorLines = {}
    local factorRow = {}
    local activeFactorCount = 0
    local maxFactorIntensity = 0

    local function getFactorIntensityColor(intensity)
        local t = math.clamp(tonumber(intensity) or 0, 0, 1)
        return {
            0.92 + 0.08 * t,
            0.96 - 0.76 * t,
            1.00 - 0.80 * t,
            1
        }
    end

    for index, entry in ipairs(factorEntries) do
        local intensity = math.max(tonumber(entry.intensity) or 0, 0)
        if intensity > 0.0001 then
            activeFactorCount = activeFactorCount + 1
        end
        maxFactorIntensity = math.max(maxFactorIntensity, intensity)
        table.insert(factorRow, {
            text = string.format(
                "%s%s:%.2f",
                #factorRow > 0 and " | " or "",
                tostring(entry.abbreviation or entry.id or "?"),
                intensity
            ),
            color = getFactorIntensityColor(intensity)
        })

        if #factorRow >= 20 or index == #factorEntries then
            table.insert(factorLines, {
                text = "",
                color = {0.92, 0.96, 1.0, 1},
                sizeScale = 1.0,
                segments = factorRow
            })
            factorRow = {}
        end
    end

    if #factorLines == 0 then
        addLine(factorLines, "No factors registered", {0.92, 0.96, 1.0, 1})
    end

    local factorFrame = spec.factorFrame or {}
    local factorSectionTitle = string.format(
        "Factors [g:%d active:%d/%d max:%.3f]",
        math.floor(tonumber(factorFrame.generation) or 0),
        activeFactorCount,
        #factorEntries,
        maxFactorIntensity
    )
    local factorSections = {
        {title = factorSectionTitle, lines = factorLines}
    }

    local function getComponentDebugName(definition)
        if definition == nil then
            return "?"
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
                            "  %s R:%.2f E:%.2f S:%.2f (-%.1f%%/h)",
                            getComponentDebugName(componentDefinition),
                            tonumber(componentState.resource) or 0,
                            tonumber(componentState.efficiency) or 0,
                            tonumber(componentState.stress) or 0,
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
            title = getComponentDebugName(systemDefinition),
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
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local maintenanceInterval = math.max(tonumber(ADS_Config.WEAR.MAINTENANCE_INTERVAL) or 5, 0.0001)
    local consumablesProgressPerHour = 1 / maintenanceInterval
    local function perHourPercent(perIntervalValue)
        return math.max(tonumber(perIntervalValue) or 0, 0) * consumablesProgressPerHour * 100
    end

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
        (tonumber(fuelFilterDbg.fuelSystemCondition) or 0) * 100,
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
        (tonumber(coolantDbg.coolingSystemCondition) or 0) * 100,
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
        table.insert(lubricationPointSections, {title = title, lines = lines})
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

    local transmissionType = AdvancedDamageSystem.getTransmissionType ~= nil
        and AdvancedDamageSystem.getTransmissionType(vehicle)
        or "unknown"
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

        if spec.currentState == states.OVERHAUL then
            local overhaulSystemStart = spec.pendingOverhaulSystemStart or {}
            local overhaulSystemTarget = spec.pendingOverhaulSystemTarget or {}
            local overhaulStressStart = spec.pendingOverhaulSystemStressStart or {}
            local overhaulStressTarget = spec.pendingOverhaulSystemStressTarget or {}
            local conditionEntries = buildPendingSystemTransitionEntries(
                overhaulSystemStart,
                overhaulSystemTarget,
                function(systemKey)
                    local systemData = spec.systems and spec.systems[systemKey]
                    return type(systemData) == "table" and (tonumber(systemData.condition) or 0) or 0
                end,
                function(value)
                    return string.format("%.3f", tonumber(value) or 0)
                end
            )
            local stressEntries = buildPendingSystemTransitionEntries(
                overhaulStressStart,
                overhaulStressTarget,
                function(systemKey)
                    local systemData = spec.systems and spec.systems[systemKey]
                    return type(systemData) == "table" and (tonumber(systemData.stress) or 0) or 0
                end,
                function(value)
                    return string.format("%.3f", tonumber(value) or 0)
                end
            )

            addLine(serviceDataLines, "ovh cond:", {1, 0.95, 0.75, 1}, 0.95)
            local conditionLines = packEntries(conditionEntries, 2, {1, 0.95, 0.75, 1}, 0.95)
            for _, line in ipairs(conditionLines) do
                table.insert(serviceDataLines, line)
            end

            addLine(serviceDataLines, "ovh stress:", {1, 0.95, 0.75, 1}, 0.95)
            local stressLines = packEntries(stressEntries, 2, {1, 0.95, 0.75, 1}, 0.95)
            for _, line in ipairs(stressLines) do
                table.insert(serviceDataLines, line)
            end
        elseif spec.currentState == states.REPAIR then
            local repairStressEntries = buildPendingSystemTransitionEntries(
                spec.pendingRepairSystemStressStart or {},
                spec.pendingRepairSystemStressTarget or {},
                function(systemKey)
                    local systemData = spec.systems and spec.systems[systemKey]
                    return type(systemData) == "table" and (tonumber(systemData.stress) or 0) or 0
                end,
                function(value)
                    return string.format("%.3f", tonumber(value) or 0)
                end
            )

            if #repairStressEntries > 0 then
                addLine(serviceDataLines, "rep stress:", {1, 0.95, 0.75, 1}, 0.95)
                local repairStressLines = packEntries(repairStressEntries, 2, {1, 0.95, 0.75, 1}, 0.95)
                for _, line in ipairs(repairStressLines) do
                    table.insert(serviceDataLines, line)
                end
            end
        end

        addLine(serviceDataLines, "sel: " .. listToString(pendingSelectedBreakdowns), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, "insp: " .. listToString(pendingInspectionQueue), {1, 0.95, 0.75, 1}, 0.95)
        addLine(serviceDataLines, "rep: " .. listToString(pendingRepairQueue), {1, 0.95, 0.75, 1}, 0.95)
    end

    local overviewSection = {title = "Overall", lines = overviewLines}
    local sections = {
        {title = "Engine Lub", lines = engineLubLines},
        {title = "Tran/Hyd Lub", lines = transmissionHydraulicLubLines},
        {title = "Fuel Filter", lines = fuelFilterLines},
        {title = "Coolant", lines = coolantLines},
        {title = "Battery Wear", lines = batteryConsumableLines},
        {title = "", lines = {}, showTitle = false},
        {title = "Engine Temp", lines = engineTempLines}
    }
    local lubricationSectionInsertIndex = 3
    for _, lubricationSection in ipairs(lubricationPointSections) do
        table.insert(sections, lubricationSectionInsertIndex, lubricationSection)
        lubricationSectionInsertIndex = lubricationSectionInsertIndex + 1
    end
    local implementLines = {}
    addLine(implementLines, "", {1, 1, 1, 1}, 0.95)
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
        table.insert(sections, {title = string.format("Tran Temp (%s)", transmissionType), lines = transmissionTempLines})
    end

    table.insert(sections, {title = "Drivetrain", lines = drivetrainLines})
    table.insert(sections, {title = "Battery", lines = batteryLines, showTitle = false})
    if isUnderService then
        table.insert(sections, {title = "Service Data", lines = serviceDataLines})
    end
    if #breakdownEntries > 0 then
        table.insert(sections, {title = "Active Breakdowns", lines = breakdownLines})
    end
    if #effectEntries > 0 then
        table.insert(sections, {title = "Active Effects", lines = effectLines})
    end

    if #aiCruiseLines > 0 then
        table.insert(sections, {title = "AI Cruise Control", lines = aiCruiseLines})
    end

    table.insert(sections, {title = "Implements", lines = implementLines, showTitle = false})

    local factorColumns = math.min(8, math.max(#factorSections, 1))
    local factorGapX = 0.00012
    local factorGapY = sectionGap * 0.16
    local factorRows = (#factorSections > 0) and math.ceil(#factorSections / factorColumns) or 0
    local rowHeights = {}
    local totalFactorHeight = 0

    for row = 1, factorRows do
        local rowMaxLines = 0
        for col = 1, factorColumns do
            local index = (row - 1) * factorColumns + col
            local section = factorSections[index]
            if section ~= nil then
                rowMaxLines = math.max(rowMaxLines, #section.lines)
            end
        end
        local rowHeight = (rowMaxLines + 1) * activeLineHeight
        rowHeights[row] = rowHeight
        totalFactorHeight = totalFactorHeight + rowHeight
    end
    if factorRows > 1 then
        totalFactorHeight = totalFactorHeight + (factorRows - 1) * factorGapY
    end

    local componentColumns = 6
    local componentGapX = factorGapX
    local componentMaxLines = 0
    for _, section in ipairs(componentSections) do
        componentMaxLines = math.max(componentMaxLines, #section.lines)
    end
    local totalComponentHeight = #componentSections > 0
        and (componentMaxLines + 1) * activeLineHeight
        or 0

    local totalSectionHeight = 0
    local allLinearSections = {}
    table.insert(allLinearSections, overviewSection)
    for _, section in ipairs(sections) do
        table.insert(allLinearSections, section)
    end

    for _, section in ipairs(allLinearSections) do
        totalSectionHeight = totalSectionHeight + (math.max(#section.lines, 1) * activeLineHeight)
    end
    if #factorSections > 0 then
        totalSectionHeight = totalSectionHeight + sectionGap + totalFactorHeight + sectionGap
    end
    if #componentSections > 0 then
        totalSectionHeight = totalSectionHeight + totalComponentHeight + sectionGap
    end

    local dynamicHeight = (panel.padding * 2) + activeHeaderSize + totalSectionHeight + 0.02

    local textStartX = panel.x + panel.padding
    local currentY = panel.y + dynamicHeight - panel.padding

    local vehicleTypeCategory = self:getVehicleTypeCategoryLabel(vehicle)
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

    drawSection(overviewSection)

    if #factorSections > 0 then
        currentY = currentY - sectionGap
        local gridStartX = textStartX
        local gridAvailableWidth = panel.width - panel.padding * 2
        local cardWidth = (gridAvailableWidth - (factorColumns - 1) * factorGapX) / factorColumns
        local rowY = currentY

        for row = 1, factorRows do
            local rowHeight = rowHeights[row] or activeLineHeight
            for col = 1, factorColumns do
                local index = (row - 1) * factorColumns + col
                local section = factorSections[index]
                if section ~= nil then
                    local cardX = gridStartX + (col - 1) * (cardWidth + factorGapX)
                    local cardY = rowY
                    queueText(cardX, cardY, activeNormalSize, section.title .. ":", {1, 1, 1, 1}, false)

                    local cardLineY = cardY - activeLineHeight
                    for _, line in ipairs(section.lines) do
                        local lineText = line.text or ""
                        local lineColor = line.color or {1, 1, 1, 1}
                        local lineSize = activeNormalSize * (line.sizeScale or 1.0)
                        if line.segments ~= nil then
                            local segmentX = cardX + 0.003
                            for _, segment in ipairs(line.segments) do
                                local segmentText = segment.text or ""
                                queueText(
                                    segmentX,
                                    cardLineY,
                                    lineSize,
                                    segmentText,
                                    segment.color or lineColor,
                                    false
                                )
                                segmentX = segmentX + getTextWidth(lineSize, segmentText)
                            end
                        else
                            queueText(cardX + 0.003, cardLineY, lineSize, lineText, lineColor, false)
                        end
                        cardLineY = cardLineY - activeLineHeight
                    end
                end
            end

            rowY = rowY - rowHeight
            if row < factorRows then
                rowY = rowY - factorGapY
            end
        end

        currentY = currentY - totalFactorHeight
        currentY = currentY - sectionGap
    end

    if #componentSections > 0 then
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

        currentY = currentY - totalComponentHeight - sectionGap
    end

    for _, section in ipairs(sections) do
        drawSection(section)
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

    self:renderActiveVehicleDebugCache(cache)
end

function ADS_Hud:drawFactorStatsVehicleHUD(vehicle, spec, panel, activeHeaderSize, activeNormalSize, activeLineHeight, sectionGap)
    local function addLine(target, text, color, sizeScale)
        table.insert(target, {
            text = text,
            color = color or {1, 1, 1, 1},
            sizeScale = sizeScale or 1.0
        })
    end

    local function packEntries(entries, maxPerLine, color, sizeScale)
        local lines = {}
        if #entries == 0 then
            addLine(lines, "-", color, sizeScale)
            return lines
        end

        local lineEntries = {}
        for i, entry in ipairs(entries) do
            table.insert(lineEntries, entry)
            if #lineEntries >= maxPerLine or i == #entries then
                addLine(lines, table.concat(lineEntries, " | "), color, sizeScale)
                lineEntries = {}
            end
        end

        return lines
    end

    local function toPct(value)
        return (tonumber(value) or 0) * 100
    end

    local function getSystemTitle(systemKey)
        local names = {
            engine = "Engine",
            transmission = "Transmission",
            hydraulics = "Hydraulics",
            cooling = "Cooling",
            electrical = "Electrical",
            chassis = "Chassis",
            fuel = "Fuel",
            workprocess = "Work Process",
            materialFlow = "Material Flow"
        }
        return names[systemKey] or tostring(systemKey)
    end

    local aliasToDebugKey = {}
    for debugKey, alias in pairs(AdvancedDamageSystem.FACTOR_STATS_ALIASES or {}) do
        aliasToDebugKey[tostring(alias)] = tostring(debugKey)
    end

    local function buildFactorExtraInfo(debugKey, dbg)
        if type(dbg) ~= "table" then
            return nil
        end

        if debugKey == "heavyLiftFactor" then
            local ratio = tonumber(dbg.heavyLiftMassRatio)
            if ratio ~= nil then
                return string.format("massRatio %.3f", ratio)
            end
        elseif debugKey == "sharpAngleFactor" then
            local angle = tonumber(dbg.ptoSharpAngleDeg)
            if angle ~= nil then
                return string.format("angle %.1fdeg", angle)
            end
        elseif debugKey == "steerLoadFactor" then
            local parts = {}
            if dbg.steerLowSpeedFactor ~= nil then
                table.insert(parts, string.format("lowSp %.3f", tonumber(dbg.steerLowSpeedFactor) or 0))
            end
            if dbg.steerGroundFrictionCoeff ~= nil then
                table.insert(parts, string.format("friction %.3f", tonumber(dbg.steerGroundFrictionCoeff) or 0))
            end
            if dbg.steerMoving ~= nil then
                table.insert(parts, string.format("moving %s", tostring(dbg.steerMoving == true)))
            end
            if #parts > 0 then
                return table.concat(parts, " | ")
            end
        elseif debugKey == "brakeMassFactor" then
            local parts = {}
            if dbg.brakeMassRatio ~= nil then
                table.insert(parts, string.format("massRatio %.3f", tonumber(dbg.brakeMassRatio) or 0))
            end
            if dbg.brakePedal ~= nil then
                table.insert(parts, string.format("brake %.3f", tonumber(dbg.brakePedal) or 0))
            end
            if #parts > 0 then
                return table.concat(parts, " | ")
            end
        elseif debugKey == "vibFactor" then
            local parts = {}
            if dbg.vibSignal ~= nil then
                table.insert(parts, string.format("signal %.3f", tonumber(dbg.vibSignal) or 0))
            end
            if dbg.vibFieldMultiplier ~= nil then
                table.insert(parts, string.format("field %.3f", tonumber(dbg.vibFieldMultiplier) or 0))
            end
            if #parts > 0 then
                return table.concat(parts, " | ")
            end
        elseif debugKey == "motorLoadFactor" then
            if dbg.motorLoad ~= nil then
                return string.format("load %.3f", tonumber(dbg.motorLoad) or 0)
            end
        elseif debugKey == "highPressureFactor" then
            if dbg.currentFuelUsageRatio ~= nil then
                return string.format("ratio %.3f", tonumber(dbg.currentFuelUsageRatio) or 0)
            end
        elseif debugKey == "airSupplyFactor" then
            if dbg.engineAirSupplyLevel ~= nil then
                return string.format("supply %.1f%%", (tonumber(dbg.engineAirSupplyLevel) or 0) * 100)
            end
        elseif debugKey == "coldMotorFactor" then
            local parts = {}
            if dbg.engineTemperature ~= nil then
                table.insert(parts, string.format("temp %.1fC", tonumber(dbg.engineTemperature) or 0))
            end
            if dbg.rpmLoad ~= nil then
                table.insert(parts, string.format("rpm %.3f", tonumber(dbg.rpmLoad) or 0))
            end
            if #parts > 0 then
                return table.concat(parts, " | ")
            end
        elseif debugKey == "hotMotorFactor" or debugKey == "overheatFactor" then
            if dbg.engineTemperature ~= nil then
                return string.format("temp %.1fC", tonumber(dbg.engineTemperature) or 0)
            end
        elseif debugKey == "coldShockFactor" then
            local parts = {}
            if dbg.engineTemperature ~= nil then
                table.insert(parts, string.format("temp %.1fC", tonumber(dbg.engineTemperature) or 0))
            end
            if dbg.rpmLoad ~= nil then
                table.insert(parts, string.format("rpm %.3f", tonumber(dbg.rpmLoad) or 0))
            end
            if #parts > 0 then
                return table.concat(parts, " | ")
            end
        elseif debugKey == "highCoolingFactor" then
            if dbg.thermostatState ~= nil then
                return string.format("therm %.3f", tonumber(dbg.thermostatState) or 0)
            end
        end

        return nil
    end

    local sections = {}
    local factorStatsRaw = spec.factorStats or {}
    local factorStats = {}
    for rawSystemKey, rawStats in pairs(factorStatsRaw) do
        if type(rawStats) == "table" then
            local normalizedKey = tostring(rawSystemKey)
            local loweredKey = string.lower(normalizedKey)
            if loweredKey == "workprocess" then
                normalizedKey = "workprocess"
            elseif loweredKey == "materialflow" then
                normalizedKey = "materialFlow"
            end

            if factorStats[normalizedKey] == nil then
                factorStats[normalizedKey] = {}
            end

            for statKey, statValue in pairs(rawStats) do
                local numericValue = tonumber(statValue)
                if numericValue ~= nil then
                    factorStats[normalizedKey][statKey] = (tonumber(factorStats[normalizedKey][statKey]) or 0) + numericValue
                end
            end
        end
    end

    local orderedSystems = {
        "engine", "transmission", "hydraulics", "cooling",
        "electrical", "chassis", "fuel", "workprocess", "materialFlow"
    }

    local usedSystems = {}
    for _, systemKey in ipairs(orderedSystems) do
        local stats = factorStats[systemKey]
        if type(stats) == "table" then
            usedSystems[systemKey] = true
            local lines = {}
            local dbg = type(spec.debugData) == "table" and spec.debugData[systemKey] or nil
            local systemStressMultiplier = tonumber(ADS_Config.WEAR.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey]) or 1
            addLine(lines, string.format(
                "total: %.3f%% | stress: %.3f%%",
                toPct(stats.total),
                toPct(stats.stress)
            ), {1, 1, 1, 1}, 0.95)

            if type(dbg) == "table" then
                addLine(lines, string.format(
                    "breakdown: %.3f%% | critical: %.3f%%",
                    toPct(dbg.breakdownProbability or 0),
                    toPct(dbg.critBreakdownProbability or 0)
                ), {1, 0.92, 0.78, 1}, 0.9)
            end

            local factorEntries = {}
            for key, value in pairs(stats) do
                if key ~= "total" and key ~= "stress" and key ~= "operatingHours" then
                    local numericValue = tonumber(value)
                    if numericValue ~= nil and math.abs(numericValue) > 0 then
                        table.insert(factorEntries, { key = key, value = numericValue })
                    end
                end
            end

            table.sort(factorEntries, function(a, b)
                return math.abs(a.value) > math.abs(b.value)
            end)

            if #factorEntries > 0 then
                addLine(lines, "", {1, 1, 1, 1}, 0.9)
            end

            for _, entry in ipairs(factorEntries) do
                local alias = tostring(entry.key)
                local accumulatedConditionDamage = tonumber(entry.value) or 0
                local accumulatedStressDamage = accumulatedConditionDamage * systemStressMultiplier
                local debugKey = aliasToDebugKey[alias]
                local currentValue = 0
                if debugKey ~= nil and type(dbg) == "table" then
                    currentValue = tonumber(dbg[debugKey]) or 0
                end

                local lineText = string.format(
                    "%s: %.3f%% | %.3f%% | %.3f%%",
                    alias,
                    toPct(currentValue),
                    toPct(accumulatedConditionDamage),
                    toPct(accumulatedStressDamage)
                )

                local extraInfo = buildFactorExtraInfo(debugKey, dbg)
                if extraInfo ~= nil and extraInfo ~= "" then
                    lineText = lineText .. " (" .. extraInfo .. ")"
                end

                addLine(lines, lineText, {0.92, 0.96, 1.0, 1}, 0.9)
            end

            table.insert(sections, { title = getSystemTitle(systemKey), lines = lines })
        end
    end

    for systemKey, stats in pairs(factorStats) do
        if type(stats) == "table" and not usedSystems[systemKey] then
            local lines = {}
            local dbg = type(spec.debugData) == "table" and spec.debugData[systemKey] or nil
            addLine(lines, string.format(
                "total: %.3f%% | stress: %.3f%%",
                toPct(stats.total),
                toPct(stats.stress)
            ), {1, 1, 1, 1}, 0.95)
            if type(dbg) == "table" then
                addLine(lines, string.format(
                    "breakdown: %.3f%% | critical: %.3f%%",
                    toPct(dbg.breakdownProbability or 0),
                    toPct(dbg.critBreakdownProbability or 0)
                ), {1, 0.92, 0.78, 1}, 0.9)
            end
            table.insert(sections, { title = getSystemTitle(systemKey), lines = lines })
        end
    end

    local totalSectionHeight = 0
    for _, section in ipairs(sections) do
        totalSectionHeight = totalSectionHeight + (math.max(#section.lines, 1) * activeLineHeight)
    end
    totalSectionHeight = totalSectionHeight + (math.max(#sections - 1, 0) * sectionGap)

    local dynamicHeight = (panel.padding * 2) + activeHeaderSize + totalSectionHeight + 0.02
    if panel.background ~= nil then
        self:drawPanelBackground(
            panel.background,
            panel.x,
            panel.y,
            panel.width,
            dynamicHeight,
            {0, 0, 0, 0.7}
        )
    end

    local textStartX = panel.x + panel.padding
    local currentY = panel.y + dynamicHeight - panel.padding

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    setTextBold(true)
    setTextColor(1, 1, 1, 1)
    local vehicleTypeCategory = self:getVehicleTypeCategoryLabel(vehicle)
    local headerText = string.format("%s %s | Type/Category/ADS: %s [Factor Stats]", vehicle:getFullName(), tostring(spec.year), vehicleTypeCategory)
    renderText(textStartX, currentY, activeHeaderSize, headerText)
    setTextBold(false)
    currentY = currentY - activeHeaderSize - activeLineHeight

    local function drawSection(section)
        local sectionLines = section.lines or {}
        if #sectionLines == 0 then
            setTextColor(1, 1, 1, 1)
            renderText(textStartX, currentY, activeNormalSize, section.title .. ":")
            currentY = currentY - activeLineHeight
            return
        end

        local firstLine = sectionLines[1]
        local firstColor = firstLine.color or {1, 1, 1, 1}
        local firstSize = activeNormalSize * (firstLine.sizeScale or 1.0)
        setTextColor(firstColor[1], firstColor[2], firstColor[3], firstColor[4] or 1)
        renderText(textStartX, currentY, firstSize, section.title .. ": " .. (firstLine.text or ""))
        currentY = currentY - activeLineHeight

        for index = 2, #sectionLines do
            local line = sectionLines[index]
            local lineText = line.text or ""
            local lineColor = line.color or {1, 1, 1, 1}
            local lineSize = activeNormalSize * (line.sizeScale or 1.0)
            setTextColor(lineColor[1], lineColor[2], lineColor[3], lineColor[4] or 1)
            renderText(textStartX + 0.01, currentY, lineSize, lineText)
            currentY = currentY - activeLineHeight
        end
    end

    for index, section in ipairs(sections) do
        drawSection(section)
        if index < #sections then
            currentY = currentY - sectionGap
        end
    end

    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                             DEBAG HUD INACTIVE
-- =====================================================================================

function ADS_Hud:drawManagerHUD()
    if ADS_Main == nil or ADS_Main.vehicles == nil or next(ADS_Main.vehicles) == nil then
        return
    end

    local panel = self.managerDebugPanel
    local textSettings = self.text

    local vehicleLines = {}
    for vehicleId, vehicle in pairs(ADS_Main.vehicles) do
        if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil then
            local line = string.format("%s | condition: %.2f%%",
                                        vehicle:getFullName(),
                                        vehicle:getConditionLevel() * 100)
            table.insert(vehicleLines, line)
        end
    end

    if #vehicleLines == 0 then
        return
    end

    table.sort(vehicleLines)

    local maxVehicleLines = 20
    local shownVehicleCount = math.min(#vehicleLines, maxVehicleLines)
    local hiddenVehicleCount = math.max(#vehicleLines - shownVehicleCount, 0)
    local hasOverflowLine = hiddenVehicleCount > 0

    local totalLines = shownVehicleCount + 1 + (hasOverflowLine and 1 or 0)
    local dynamicHeight = (panel.padding * 2) + textSettings.headerSize + (totalLines * panel.lineHeight)
    local panelY = panel.y - dynamicHeight

    if panel.background ~= nil then
        self:drawPanelBackground(
            panel.background,
            panel.x,
            panelY,
            panel.width,
            dynamicHeight,
            {0, 0, 0, 0.7}
        )
    end

    setTextColor(unpack(textSettings.color))
    
    local textStartX = panel.x + panel.padding
    local currentY = panel.y - panel.padding - 0.005

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    setTextBold(true)
    renderText(textStartX, currentY, textSettings.headerSize, "ADS Monitored Vehicles")
    setTextBold(false)

    for i = 1, shownVehicleCount do
        local line = vehicleLines[i]
        currentY = currentY - panel.lineHeight
        renderText(textStartX, currentY, textSettings.normalSize, line)
    end

    if hasOverflowLine then
        currentY = currentY - panel.lineHeight
        renderText(textStartX, currentY, textSettings.normalSize, string.format("and %d more vehicles...", hiddenVehicleCount))
    end

    setTextColor(1, 1, 1, 1)
end


-- =====================================================================================
--                             DAMAGE BAR CONTROL
-- =====================================================================================

local originalSpeedMeterDisplayDraw = SpeedMeterDisplay.draw
SpeedMeterDisplay.draw = function(self, ...)
    local vehicle = self.vehicle
    if vehicle == nil or not self.isVehicleDrawSafe or vehicle.rootVehicle == nil then
        return originalSpeedMeterDisplayDraw(self, ...)
    end

    local selectedTool = nil
    local useCustomValue = false
    local customDamageAmount = 0

    for _, implement in ipairs(vehicle.rootVehicle.childVehicles) do
        if implement:getIsSelected() and implement.getDamageShowOnHud ~= nil and implement:getDamageShowOnHud() then
            selectedTool = implement
            break
        end
    end

    if selectedTool ~= nil then
        useCustomValue = true
        if selectedTool.spec_AdvancedDamageSystem ~= nil then
            local condition, isCompleteInspection = vehicle:getLastInspectedCondition()
            condition = math.clamp(condition or 0, 0, 1)
            if isCompleteInspection then
                customDamageAmount = 1 - condition
            elseif condition > 0.8 then
                customDamageAmount = 0.0
            elseif condition > 0.6 then
                customDamageAmount = 0.25
            elseif condition > 0.4 then
                customDamageAmount = 0.5
            elseif condition > 0.2 then
                customDamageAmount = 0.75
            else
                customDamageAmount = 1.0
            end
        else
            customDamageAmount = selectedTool:getDamageAmount()
        end
    end

    local originalGetDamageMethods = {}
    if useCustomValue then
        local allVehicles = vehicle.rootVehicle.childVehicles
        
        for _, v in ipairs(allVehicles) do
            originalGetDamageMethods[v] = v.getDamageAmount 
            v.getDamageAmount = function() 
                return customDamageAmount 
            end
        end
    end

    local result = originalSpeedMeterDisplayDraw(self, ...)

    if useCustomValue then
        for vehicleInstance, originalMethod in pairs(originalGetDamageMethods) do
            vehicleInstance.getDamageAmount = originalMethod
        end
    end
    return result
end

-- =====================================================================================
--                         VEHICLE INFO PANEL
-- =====================================================================================

function ADS_Hud:showInfoVehicle(box)
    if self.spec_AdvancedDamageSystem ~= nil and not self:getIsADSExcluded() then
        local spec = self.spec_AdvancedDamageSystem
        
        box:addLine(g_i18n:getText('ads_ws_label_condition'), ADS_Utils.formatCondition(self:getLastInspectedCondition()))
        box:addLine(g_i18n:getText("ads_ws_label_last_inspection"), ADS_Utils.formatTimeAgo(self:getLastInspectionDate()))
        box:addLine(g_i18n:getText("ads_ws_label_last_maintenance"), ADS_Utils.formatTimeAgo(self:getLastMaintenanceDate()))
        if spec.currentState ~= AdvancedDamageSystem.STATUS.READY and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
            local maintenanceStatusText = string.format(g_i18n:getText("ads_spec_last_maintenance_until_format"), g_i18n:getText(spec.currentState), ADS_Utils.formatFinishTime(self:getServiceFinishTime()))
            box:addLine(maintenanceStatusText)
        end
    end
end

Vehicle.showInfo = Utils.appendedFunction(Vehicle.showInfo, ADS_Hud.showInfoVehicle)





