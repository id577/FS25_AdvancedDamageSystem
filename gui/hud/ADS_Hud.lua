ADS_Hud = {}
ADS_Hud.modDirectory = g_currentModDirectory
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

    self.panelBackgroundRounded = self.modDirectory .. "images/textures/ui/panelRounded.dds"

    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "images/icons/hud/ads_dashboardHud.xml", "ads_DashboardHud")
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

    ADS_DebugPanel.initialize(self)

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
    ADS_DebugPanel.setVisible(self, isVisible)
end

function ADS_Hud:setVehicle(vehicle)
    ADS_DebugPanel.onVehicleChanged(self, vehicle)
    if self.vehicle ~= vehicle then
        self.indicatorRuntime = {}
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
    local colors = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.COLORS or nil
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

    local sampleName = config.sampleName
    if sampleName == nil then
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

    if ADS_Audio == nil or not ADS_Audio.play(vehicle, "vehicle." .. sampleName) then
        return false
    end
    runtimeState.lastSoundTime = now
    runtimeState.soundPlayedForCurrentActivation = true
    runtimeState.lastSoundSeverity = severity or 0
    return true
end

function ADS_Hud:syncIndicatorActivation(indicatorId, shouldLight, targetColor)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local colors = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.COLORS or nil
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

-- =====================================================================================
--                              DRAW
-- =====================================================================================

function ADS_Hud:draw()
    if g_currentMission == nil or not g_currentMission.hud.isVisible then
        return
    end

    if not ADS_DebugPanel.getIsCursorActive(self) then
        self:updateNotificationMouseInput()
    end

    self:drawNotificationPanel()
    ADS_DebugPanel.draw(self)
    self:drawCanisterPour()

    if self.vehicle ~= nil then
        self:drawThrottlePedalLimit()
        self:drawDashboard()
    end
end

function ADS_Hud:drawThrottlePedalLimit()
    local vehicle = self.vehicle
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.throttleAdjustmentModeActive ~= true then
        return
    end

    local value = math.clamp(tonumber(spec.acceleratorPedalLimit) or 1.0, 0.0, 1.0)
    local marginPixels = 2.5
    local trackWidth = self:scalePixelToScreenWidth(6.4)
    local trackHeight = self:scalePixelToScreenHeight(160)
    local marginWidth = self:scalePixelToScreenWidth(marginPixels)
    local marginHeight = self:scalePixelToScreenHeight(marginPixels)
    local backgroundWidth = trackWidth + marginWidth * 2
    local backgroundHeight = trackHeight + marginHeight * 2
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
    local trackX = backgroundX + marginWidth
    local trackY = backgroundY + marginHeight

    self:drawPanelBackground(self.panelBackgroundRounded, backgroundX, backgroundY, backgroundWidth, backgroundHeight, {0, 0, 0, 0.7})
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

    local textSize = self:scalePixelToScreenHeight(16)
    local textX = backgroundX + backgroundWidth * 0.5
    local textY = backgroundY + backgroundHeight + self:scalePixelToScreenHeight(7)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(1, 1, 1, 1)
    setTextBold(true)
    renderText(textX, textY, textSize, string.format("%d%%", math.floor(value * 100 + 0.5)))
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
end

-- Horizontal refill gauge at the bottom of the screen while a canister is
-- poured. Uses the inspection dipstick scale so MIN/MAX sit where the player
-- already knows them from the inspection dialog.
function ADS_Hud:drawCanisterPour()
    if ADS_Canisters == nil or ADS_InspectionDialog == nil then
        return
    end

    local display = ADS_Canisters.getLocalPourDisplay()
    if display == nil then
        return
    end

    local level = display.level
    local unitText = g_i18n:getText("ads_ws_liters_unit")
    local valueText = string.format("%.1f / %.1f %s", display.liters, display.capacity, unitText)
    local widestText = string.format("%.1f / %.1f %s", display.capacity, display.capacity, unitText)

    local valueTextSize = self:scalePixelToScreenHeight(16)
    local limitTextSize = self:scalePixelToScreenHeight(9)
    local trackWidth = self:scalePixelToScreenWidth(320)
    local trackHeight = self:scalePixelToScreenHeight(8)
    local marginWidth = self:scalePixelToScreenWidth(10)
    local marginHeight = self:scalePixelToScreenHeight(8)
    local labelHeight = self:scalePixelToScreenHeight(12)
    local textGap = self:scalePixelToScreenWidth(14)
    local textWidth = getTextWidth(valueTextSize, widestText)

    local backgroundWidth = marginWidth * 2 + trackWidth + textGap + textWidth
    local backgroundHeight = marginHeight * 2 + labelHeight + trackHeight
    local backgroundX = 0.5 - backgroundWidth * 0.5
    local backgroundY = (g_hudAnchorBottom or 0.02) + self:scalePixelToScreenHeight(90)
    local trackX = backgroundX + marginWidth
    local trackY = backgroundY + marginHeight

    self:drawPanelBackground(self.panelBackgroundRounded, backgroundX, backgroundY, backgroundWidth, backgroundHeight, {0, 0, 0, 0.7})
    drawFilledRect(trackX, trackY, trackWidth, trackHeight, 0, 0, 0, 1)

    local fillWidth = trackWidth * ADS_InspectionDialog.getDipstickBarPosition(level)
    if fillWidth > 0 then
        local fillColor = ADS_InspectionDialog.getDipstickBarColor(level)
        drawFilledRect(trackX, trackY, fillWidth, trackHeight, fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)
    end

    local markWidth = self:scalePixelToScreenWidth(2)
    local markOverhang = self:scalePixelToScreenHeight(2)
    local markHeight = trackHeight + markOverhang * 2
    drawFilledRect(trackX + math.max(fillWidth - markWidth * 0.5, 0), trackY - markOverhang, markWidth, markHeight, 1, 1, 1, 1)

    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(0.6, 0.6, 0.6, 1)
    local limits = {
        { position = ADS_InspectionDialog.DIPSTICK_MIN_POSITION, text = "MIN" },
        { position = ADS_InspectionDialog.DIPSTICK_MAX_POSITION, text = "MAX" }
    }
    for _, limit in ipairs(limits) do
        local markX = trackX + trackWidth * limit.position - markWidth * 0.5
        drawFilledRect(markX, trackY - markOverhang, markWidth, markHeight, 0.6, 0.6, 0.6, 1)
        renderText(markX + markWidth * 0.5, trackY + trackHeight + markOverhang + self:scalePixelToScreenHeight(2), limitTextSize, limit.text)
    end

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(1, 1, 1, 1)
    setTextBold(true)
    renderText(trackX + trackWidth + textGap, backgroundY + backgroundHeight * 0.5, valueTextSize, valueText)
    setTextBold(false)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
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

    if playSound and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.notification")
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

    self.indicators.oil.offsetX, self.indicators.oil.offsetY = self:scalePixelValuesToScreenVector(-45, -32)
    local oilWidth, oilHeight = self:scalePixelValuesToScreenVector(19, 19)
    self.indicators.oil.icon:setDimension(oilWidth, oilHeight)

    self.indicators.engine.offsetX, self.indicators.engine.offsetY = self:scalePixelValuesToScreenVector(-45, 10)
    local engineWidth, engineHeight = self:scalePixelValuesToScreenVector(16, 16)
    self.indicators.engine.icon:setDimension(engineWidth, engineHeight)

    self.indicators.transmission.offsetX, self.indicators.transmission.offsetY = self:scalePixelValuesToScreenVector(-45, -32)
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

end

function ADS_Hud:drawDashboard()
    if self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystem == nil or self.vehicle:getIsADSExcluded() then
        return
    end

    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_VehiclePerformance.COLORS
    local activeIndicators = spec.activeIndicators
    local hoursSinceMaintenance = vehicle:getServiceIntervalElapsedHours() or 0
    local maintenanceInterval = vehicle:getServiceInterval() or 0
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
            (spec.engineTemperature < ADS_Config.FACTORS.COLD_ENGINE.TEMPERATURE_THRESHOLD) or
            (vehicleHasCVT and not AdvancedDamageSystem.hasCVTAddon(vehicle) and spec.transmissionTemperature < ADS_Config.FACTORS.COLD_TRANSMISSION.TEMPERATURE_THRESHOLD) or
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
    -- The oil and brake lamps share one socket; the oil warning takes priority.
    -- The oil lamp never joins the startup lamp test and only appears while the
    -- engine runs with an active low-lubrication warning.
    local oilWarningActive = vehicle:getMotorState() == 4
        and calculateIndicatorTargetColor(self.indicators.oil.name, false) ~= colors.DEFAULT
    -- The transmission lamp is reserved for the transmission/hydraulic fluid
    -- condition and only appears while the engine runs.
    local transmissionWarningActive = vehicle:getMotorState() == 4
        and calculateIndicatorTargetColor(self.indicators.transmission.name, false) ~= colors.DEFAULT

    g_currentMission.hud.speedMeter.speedTextSize = self:scalePixelToScreenHeight(43)
    local speedBgX, speedBgY = g_currentMission.hud.speedMeter.speedBg:getPosition()
    local posX = speedBgX + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetX
    local posY = speedBgY + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetY

    for hudIndicatorId, hudIndicatorData in pairs(self.indicators) do
        local icon = hudIndicatorData.icon
        local targetColor = calculateIndicatorTargetColor(hudIndicatorId, true)
        local isIndicatorVisible = true

        icon:setPosition(posX + hudIndicatorData.offsetX, posY + hudIndicatorData.offsetY)
        if hudIndicatorId == self.indicators.coolant.name
            and AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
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
        elseif hudIndicatorId == self.indicators.oil.name then
            -- The oil lamp stays hidden until the low-lubrication condition lights it.
            isIndicatorVisible = oilWarningActive
        elseif hudIndicatorId == self.indicators.transmission.name then
            -- Same rules as the engine oil lamp, but the oil warning takes
            -- priority because the transmission lamp shares the brake socket.
            isIndicatorVisible = transmissionWarningActive and not oilWarningActive
        elseif hudIndicatorId == self.indicators.brakes.name
            and (oilWarningActive or transmissionWarningActive) then
            isIndicatorVisible = false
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
    local motorLoad = math.min(spec.dynamicMotorLoad or 0, 1)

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
    if motorLoad > ADS_Config.FACTORS.ENGINE_LOAD.LOAD_THRESHOLD then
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
            if condition == nil then
                customDamageAmount = 0
            elseif isCompleteInspection then
                condition = math.clamp(condition, 0, 1)
                customDamageAmount = 1 - condition
            else
                condition = math.clamp(condition, 0, 1)
                if condition > 0.8 then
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
        box:addLine(g_i18n:getText("ads_ws_label_service_interval"), ADS_Utils.formatOperatingHours(
            tonumber(self:getServiceIntervalElapsedHours()) or 0,
            tonumber(self:getServiceInterval()) or 0
        ))
        if spec.currentState ~= AdvancedDamageSystem.STATUS.READY and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
            local maintenanceStatusText = string.format(g_i18n:getText("ads_spec_last_maintenance_until_format"), g_i18n:getText(spec.currentState), ADS_Utils.formatFinishTime(self:getServiceFinishTime()))
            box:addLine(maintenanceStatusText)
        end
    end
end

Vehicle.showInfo = Utils.appendedFunction(Vehicle.showInfo, ADS_Hud.showInfoVehicle)



