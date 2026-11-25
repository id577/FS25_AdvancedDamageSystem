-- ==========================================================
--           VARIABLE TIRE PRESSURE (FS25_VariableTirePressure)
-- ==========================================================
-- Keep the pressure panel left of the ADS gauge when they overlap.
-- Apply the offset during rendering so VTP can still edit and save its
-- own position using its original mouse hit targets.

ADS_Compat_VariableTirePressure = ADS_Compat_VariableTirePressure or {}

local M = ADS_Compat_VariableTirePressure

M.modName = "FS25_VariableTirePressure"

local PANEL_GAP = 5 -- HUD pixels

local function shiftPanel(panel)
    local hud = g_currentMission ~= nil and g_currentMission.hud or nil
    local speedMeter = hud ~= nil and hud.speedMeter or nil
    if speedMeter == nil or speedMeter.speedBg == nil or ADS_Hud == nil
        or not ADS_Hud.getIsSpeedMeterExtended(speedMeter.vehicle) then
        return
    end

    local scale = hud.uiScale
    if type(scale) ~= "number" or scale <= 0 then
        scale = 1
    end
    local safeX = g_safeFrameOffsetX or 0
    local safeY = g_safeFrameOffsetY or 0
    -- Allow room for the full panel even when VTP is showing fewer axles.
    local width, height = panel.w * scale, panel.h * scale
    local x = math.max(0, math.min(safeX + panel.x * scale, 0.99 - width))
    local y = math.max(0, math.min(safeY + panel.y * scale, 0.99 - height))
    local speedBg = speedMeter.speedBg
    if y + height <= speedBg.y or y >= speedBg.y + speedBg.height or x >= speedBg.x + speedBg.width then
        return
    end

    local rightEdge = ADS_Hud.getSpeedMeterLeftEdge(speedMeter) - speedMeter:scalePixelToScreenWidth(PANEL_GAP)
    if x + width > rightEdge then
        panel.x = (math.max(0, rightEdge - width) - safeX) / scale
    end
end

local function renderPanel(hud, superFunc, ...)
    local panel = hud.panel
    if panel == nil or hud.editMode or (hud.control ~= nil and hud.control.open) then
        return superFunc(hud, ...)
    end

    local originalX = panel.x
    ADS_Compat.safeCall(M, shiftPanel, panel)
    if panel.x == originalX then
        return superFunc(hud, ...)
    end

    local ok, err = pcall(superFunc, hud, ...)
    panel.x = originalX
    if not ok then
        error(err, 0)
    end
end

function M.install(env)
    local hud = env.VTPF1HudExtension
    if type(hud) ~= "table" or type(hud.render) ~= "function" then
        return false
    end

    if not hud.adsCompatInstalled then
        hud.render = Utils.overwrittenFunction(hud.render, renderPanel)
        hud.adsCompatInstalled = true
    end
    return true
end

ADS_Compat.register(M)
