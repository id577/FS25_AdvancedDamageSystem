-- EV calculates absolute text positions once. ADS must rebuild those anchors
-- when its hydraulic column changes the gauge position. Duplicate readings
-- are hidden only inside EV's draw call, preserving the player's settings.
Utils = {overwrittenFunction = function(first, wrapper)
    return function(self, ...) return wrapper(self, first, ...) end
end}
ADS_Compat = {register = function() end, safeCall = function(_, fn, ...) fn(...) end}
ADS_Hud = {getIsSpeedMeterExtended = function(vehicle) return vehicle and vehicle.ads end}
ADS_Utils = {isHeadlessServer = function() return false end}
ADS_Config = {HUD = {SHOW_ODOMETER = true}}
ADS_Main = {hud = {}}
ADS_VehicleState = {getOdometerMeters = function(vehicle) return vehicle.meters end}
SpeedMeterDisplay = {}
dofile("gui/hud/ADS_SpeedMeter.lua")
dofile("scripts/compat/ADS_Compat_EnhancedVehicle.lua")
local function box(width, height)
    return {x = 0, y = 0, getWidth = function() return width end, getHeight = function() return height end,
        getPosition = function(self) return self.x, self.y end,
        setPosition = function(self, x, y) self.x, self.y = x, y end}
end
local ev = {hud = {diff = {}, park = {}, track = {offsetX = 0.012},
    rpm = {enabled = true}, temp = {enabled = true}, odo = {enabled = true}}}
local config = ev.hud
local hudClass = {}
function hudClass:drawHUD(token)
    self.rpm, self.temp, self.odo = config.rpm.enabled, config.temp.enabled, config.odo.enabled
    if self.fail then error("EV draw failed", 0) end
    return token, nil, true
end
local integration = ADS_Compat_EnhancedVehicle
assert(integration.install({FS25_EnhancedVehicle = ev, FS25_EnhancedVehicle_HUD = hudClass}))
local meter = {vehicle = {ads = true, spec_drivable = {}, meters = 0}, speedBg = {x = 0.6, y = 0.05, width = 0.232, height = 0.232},
    scalePixelToScreenWidth = function(_, value) return value / 1000 end,
    scalePixelToScreenHeight = function(_, value) return value / 1000 end,
    scalePixelValuesToScreenVector = function(_, x, y) return x / 1000, y / 1000 end}
local rebuilds = 0
local hud = setmetatable({isCalculated = false, speedMeter = meter, vehicle = meter.vehicle,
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
local token, empty, last = hud:drawHUD("first")
assert(token == "first" and empty == nil and last, "preserve chained HUD arguments and return values")
assert(not hud.rpm and not hud.temp and not hud.odo, "hide duplicates on the first frame, even at zero distance")
assert(config.rpm.enabled and config.temp.enabled and config.odo.enabled, "EV preferences survive drawing")
hud.isCalculated = true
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
ADS_Config.HUD.SHOW_ODOMETER = false
hud:drawHUD()
assert(not hud.rpm and not hud.temp and hud.odo, "return ODO/Trip without restoring RPM and temperature")
config.odo.enabled = false
hud:drawHUD()
assert(not hud.odo and not config.odo.enabled, "never enable an odometer disabled by the EV user")
config.odo.enabled = true
ADS_Config.HUD.SHOW_ODOMETER = true
meter.vehicle.meters = nil
hud:drawHUD()
assert(hud.odo, "EV remains available until ADS has mileage")
meter.vehicle.meters = 125
hud:drawHUD()
assert(not hud.odo and rebuilds == 2, "a new reading takes over without a geometry change")
config.temp.enabled = false
hud.fail = true
local ok, err = pcall(hud.drawHUD, hud)
assert(not ok and err == "EV draw failed", "propagate the original rendering error")
assert(config.rpm.enabled and not config.temp.enabled and config.odo.enabled, "restore EV settings on error")
hud.fail = false
config.temp.enabled = true
ev.hud.diff.offsetX, ev.hud.park.offsetX = 0.01, 0.02
meter.speedBg.x = meter.speedBg.x + 0.038
hud:drawHUD()
assert(math.abs(hud.diffBox.x - meter.speedBg.x - 0.01) < 0.000001
    and math.abs(hud.parkBox.x - meter.speedBg.x - 0.0625) < 0.000001,
    "custom differential and parking offsets remain under EV's control")
meter.vehicle.ads = false
hud:drawHUD()
assert(hud.rpm and hud.temp and hud.odo, "non-ADS vehicles retain all EV readings")
assert(math.abs(hud.diffBox.x - meter.speedBg.x - 0.01) < 0.000001,
    "non-ADS vehicles retain native EV positions")
print("ADS Enhanced Vehicle HUD tests passed")
