-- ==========================================================
--                  ENHANCED VEHICLE (FS25_EnhancedVehicle)
-- ==========================================================
-- Enhanced Vehicle draws its differential (4WD) and parking brake "P" boxes
-- in the top-left corner of the vanilla speedometer panel. The ADS
-- speedometer extension covers that corner, so for ADS vehicles both boxes
-- move up above the panel and to the left of EV's own track box. For other
-- vehicles they go back to EV's original spot.
--
-- A box the player has moved via EV's own offsetX/offsetY settings is left
-- alone.
-- Rebuild EV's native anchors when the gauge moves (hydraulic column, vehicle
-- switch or HUD scale), including its track box and fill-level display.

ADS_Compat_EnhancedVehicle = {}

local M = ADS_Compat_EnhancedVehicle

M.modName = "FS25_EnhancedVehicle"

-- Vanilla HUD pixels. gap: distance from the vanilla panel's left edge
-- (where EV's track box starts). nudge: final fine tuning, +x right, +y up.
M.LAYOUT = {
    gap = 5,
    nudgeX = 0,
    nudgeY = 0
}

local EPSILON = 1e-6

local function hasCustomOffset(ev, section)
    local config = ev.hud ~= nil and ev.hud[section] or nil
    return config ~= nil and ((config.offsetX or 0) ~= 0 or (config.offsetY or 0) ~= 0)
end

local function setBoxPosition(box, x, y)
    local currentX, currentY = box:getPosition()
    if math.abs(currentX - x) > EPSILON or math.abs(currentY - y) > EPSILON then
        box:setPosition(x, y)
    end
end

local function getAdsTargets(hud)
    local speedMeter = hud.speedMeter
    local speedBg = speedMeter.speedBg
    local layout = M.LAYOUT

    local gapX = speedMeter:scalePixelToScreenWidth(layout.gap)
    local nudgeX, nudgeY = speedMeter:scalePixelValuesToScreenVector(layout.nudgeX, layout.nudgeY)
    local margin = hud.marginElement or speedMeter:scalePixelToScreenHeight(5)

    local diffWidth, diffHeight = hud.diffBox:getWidth(), hud.diffBox:getHeight()
    local parkWidth, parkHeight = 0, 0
    if hud.parkBox ~= nil then
        parkWidth, parkHeight = hud.parkBox:getWidth(), hud.parkBox:getHeight()
    end
    local spacing = margin / 2 -- EV's own spacing between the two boxes

    -- One group [4WD][P], right edge just left of the vanilla panel edge,
    -- bottom on the same line as EV's track box above the speedometer.
    local groupWidth = diffWidth + spacing + parkWidth
    local diffX = speedBg.x - gapX - groupWidth + nudgeX
    local diffY = speedBg.y + speedBg.height + margin + nudgeY
    local parkX = diffX + diffWidth + spacing
    local parkY = diffY + diffHeight - parkHeight -- top-aligned, as in EV

    return diffX, diffY, parkX, parkY
end

local function updateBoxPositions(hud)
    -- EV computes its layout once, on the first frame the gauge is ready.
    if not hud.isCalculated or hud.diffBox == nil or hud.speedMeter == nil or hud.speedMeter.speedBg == nil then
        return
    end

    local bg = hud.speedMeter.speedBg
    local geometry = hud.adsGaugeLayout
    if geometry ~= nil and (geometry.x ~= bg.x or geometry.y ~= bg.y
        or geometry.width ~= bg.width or geometry.height ~= bg.height) then
        hud:storeScaledValues()
        hud.adsOriginalBoxPositions = nil
    end
    if geometry == nil or geometry.x ~= bg.x or geometry.y ~= bg.y
        or geometry.width ~= bg.width or geometry.height ~= bg.height then
        hud.adsGaugeLayout = {x = bg.x, y = bg.y, width = bg.width, height = bg.height}
    end

    -- The first position seen after EV's layout is its original one.
    local original = hud.adsOriginalBoxPositions
    if original == nil then
        original = {}
        original.diffX, original.diffY = hud.diffBox:getPosition()
        if hud.parkBox ~= nil then
            original.parkX, original.parkY = hud.parkBox:getPosition()
        end
        hud.adsOriginalBoxPositions = original
    end

    local ev = M.ev
    local isExtended = ADS_Hud ~= nil and ADS_Hud.getIsSpeedMeterExtended ~= nil
        and ADS_Hud.getIsSpeedMeterExtended(hud.speedMeter.vehicle)

    local diffX, diffY, parkX, parkY = original.diffX, original.diffY, original.parkX, original.parkY
    if isExtended then
        local targetDiffX, targetDiffY, targetParkX, targetParkY = getAdsTargets(hud)
        if not hasCustomOffset(ev, "diff") then
            diffX, diffY = targetDiffX, targetDiffY
        end
        if not hasCustomOffset(ev, "park") then
            parkX, parkY = targetParkX, targetParkY
        end
    end

    setBoxPosition(hud.diffBox, diffX, diffY)
    if hud.parkBox ~= nil and parkX ~= nil then
        setBoxPosition(hud.parkBox, parkX, parkY)
    end
end

function M.onBeforeDrawHUD(hud)
    ADS_Compat.safeCall(M, updateBoxPositions, hud)
end

function M.install(env)
    local ev = env.FS25_EnhancedVehicle
    local hudClass = env.FS25_EnhancedVehicle_HUD
    if type(ev) ~= "table" or type(hudClass) ~= "table" or type(hudClass.drawHUD) ~= "function" then
        return false
    end

    M.ev = ev
    if not hudClass.adsCompatInstalled then
        -- Methods are looked up on the class at call time, so this also
        -- covers the HUD instance EV has already created.
        hudClass.drawHUD = Utils.prependedFunction(hudClass.drawHUD, M.onBeforeDrawHUD)
        hudClass.adsCompatInstalled = true
    end

    return true
end

ADS_Compat.register(M)
