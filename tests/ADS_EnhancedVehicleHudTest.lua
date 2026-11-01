-- EV calculates absolute text positions once. ADS must rebuild those anchors
-- when its hydraulic column changes the gauge position, preserving EV settings.
Utils = {prependedFunction = function(first, before)
    return function(...) before(...); return first(...) end
end}
ADS_Compat = {register = function() end, safeCall = function(_, fn, ...) fn(...) end}
ADS_Hud = {getIsSpeedMeterExtended = function(vehicle) return vehicle.ads end}
dofile("scripts/compat/ADS_Compat_EnhancedVehicle.lua")
local function box(width, height)
    return {x = 0, y = 0, getWidth = function() return width end, getHeight = function() return height end,
        getPosition = function(self) return self.x, self.y end,
        setPosition = function(self, x, y) self.x, self.y = x, y end}
end
local ev = {hud = {diff = {}, park = {}, track = {offsetX = 0.012}}}
local hudClass = {drawHUD = function() end}
local integration = ADS_Compat_EnhancedVehicle
assert(integration.install({FS25_EnhancedVehicle = ev, FS25_EnhancedVehicle_HUD = hudClass}))
local meter = {vehicle = {ads = true}, speedBg = {x = 0.6, y = 0.05, width = 0.232, height = 0.232},
    scalePixelToScreenWidth = function(_, value) return value / 1000 end,
    scalePixelToScreenHeight = function(_, value) return value / 1000 end,
    scalePixelValuesToScreenVector = function(_, x, y) return x / 1000, y / 1000 end}
local rebuilds = 0
local hud = setmetatable({isCalculated = true, speedMeter = meter,
    diffBox = box(0.04, 0.02), parkBox = box(0.02, 0.02), trackBox = box(0.2, 0.04), marginElement = 0.005},
    {__index = hudClass})
function hud:storeScaledValues()
    rebuilds = rebuilds + 1
    local bg = self.speedMeter.speedBg
    self.trackBox:setPosition(bg.x + ev.hud.track.offsetX, bg.y + bg.height + self.marginElement)
    self.trackTextX = self.trackBox.x + 0.01
    self.diffBox:setPosition(bg.x + (ev.hud.diff.offsetX or 0), bg.y + bg.height - 0.02)
    self.parkBox:setPosition(bg.x + 0.0425 + (ev.hud.park.offsetX or 0), bg.y + bg.height - 0.02)
end
hud:storeScaledValues()
hud:drawHUD()
assert(hud.diffBox.x + 0.04 < meter.speedBg.x, "ADS moves differential box clear of its left arc")
local trackX, textX = hud.trackBox.x, hud.trackTextX
meter.speedBg.x = meter.speedBg.x - 0.038
hud:drawHUD()
assert(math.abs(hud.trackBox.x - trackX + 0.038) < 0.000001
    and math.abs(hud.trackTextX - textX + 0.038) < 0.000001,
    "track box and absolute text follow the wider gauge together")
assert(rebuilds == 2, "geometry change rebuilds EV exactly once")
hud:drawHUD()
assert(rebuilds == 2, "unchanged frames reuse the EV layout")
ev.hud.diff.offsetX, ev.hud.park.offsetX = 0.01, 0.02
meter.speedBg.x = meter.speedBg.x + 0.038
hud:drawHUD()
assert(math.abs(hud.diffBox.x - meter.speedBg.x - 0.01) < 0.000001
    and math.abs(hud.parkBox.x - meter.speedBg.x - 0.0625) < 0.000001,
    "custom differential and parking offsets remain under EV's control")
meter.vehicle.ads = false
hud:drawHUD()
assert(math.abs(hud.diffBox.x - meter.speedBg.x - 0.01) < 0.000001,
    "non-ADS vehicles retain native EV positions")
print("ADS Enhanced Vehicle HUD tests passed")
