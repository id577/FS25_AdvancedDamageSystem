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
-- Hide EV's RPM and temperature on ADS dashboards and its ODO/Trip row while
-- ADS displays mileage. EV keeps tracking distance and owns its HUD settings.
-- Side notices use the live damage and fuel panel bounds, including custom offsets.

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

-- EV lays out its own corners after accounting for vanilla notifications,
-- attached implements and fill types. Read them only while ADS has notices.
local function panelSpan(box, section, left, right)
    if not section or not section.enabled or not box then return end
    local bl, tr = box.bottomleft, box.topright
    if not bl or not tr or not bl.getPosition or not tr.getPosition or not tr.getWidth or not tr.getHeight
        or (bl.getVisible and not bl:getVisible()) then return end
    local x, bottom = bl:getPosition()
    local tx, ty = tr:getPosition()
    local top = ty + tr:getHeight()
    if x < right and tx + tr:getWidth() > left and bottom < top and bottom > 0 then
        return top, bottom
    end
end

function M.getNoticeObstacles(left, right)
    local hud = M.ev and M.ev.ui_hud
    local vehicle = hud and hud.vehicle
    if not vehicle or not hud.isCalculated or not hud.speedMeter or not hud.speedMeter.isVehicleDrawSafe
        or hud.speedMeter.vehicle ~= vehicle or not vehicle["spec_FS25_EnhancedVehicle.EnhancedVehicle"]
        or not M.ev.hud then return end
    local a, b, c, d
    if vehicle.spec_wearable then a, b = panelSpan(hud.dmgBox, M.ev.hud.dmg, left, right) end
    if vehicle.spec_fillUnit then c, d = panelSpan(hud.fuelBox, M.ev.hud.fuel, left, right) end
    -- Visit the upper panel first even when the player has swapped their positions.
    if c and (not a or c > a) then return c, d, a, b end
    return a, b, c, d
end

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

local function updateBoxPositions(hud, isExtended)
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

local function restoreReadings(rpm, temp, odo, ok, ...)
    if rpm then rpm.enabled = true end
    if temp then temp.enabled = true end
    if odo then odo.enabled = true end
    if not ok then error((...), 0) end
    return ...
end

local function drawHUD(hud, superFunc, ...)
    local meter = hud.speedMeter
    if ADS_Utils.isHeadlessServer() or not meter or not meter.vehicle or hud.vehicle ~= meter.vehicle then
        return superFunc(hud, ...)
    end

    local isExtended = ADS_Hud.getIsSpeedMeterExtended(meter.vehicle)
    ADS_Compat.safeCall(M, updateBoxPositions, hud, isExtended)
    local config = M.ev.hud
    if not isExtended or not config then return superFunc(hud, ...) end

    -- EV checks these switches inside drawHUD, including on its first layout
    -- frame. Only mask enabled sections and restore them even if drawing fails.
    local rpm = config.rpm and config.rpm.enabled == true and config.rpm
    local temp = config.temp and config.temp.enabled == true and config.temp
    local odo = config.odo and config.odo.enabled == true and config.odo
    if odo and ADS_SpeedMeter.getDisplayedOdometerMeters(meter) == nil then odo = nil end
    if not rpm and not temp and not odo then return superFunc(hud, ...) end

    if rpm then rpm.enabled = false end
    if temp then temp.enabled = false end
    if odo then odo.enabled = false end
    return restoreReadings(rpm, temp, odo, pcall(superFunc, hud, ...))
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
        hudClass.drawHUD = Utils.overwrittenFunction(hudClass.drawHUD, drawHUD)
        hudClass.adsCompatInstalled = true
    end

    return true
end

ADS_Compat.register(M)
