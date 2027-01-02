-- Host-only console activation, live gauges, retained results and cab changes.
math.clamp = function(value, minimum, maximum) return math.max(minimum, math.min(value, maximum)) end
RenderText = {ALIGN_LEFT = 0, VERTICAL_ALIGN_TOP = 0}
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextBold() end
function setTextColor() end
function drawFilledRect() end
function getTextWidth(size, text) return size * #text * 0.6 end

local drawn = {}
function renderText(_, _, size, text) drawn[text] = size end

local function readTranslations(language)
    local file = assert(io.open("translations/l10n_" .. language .. ".xml"))
    local xml = file:read("*a")
    file:close()
    local texts = {}
    for key, text in xml:gmatch('<text name="([^"]*)" text="([^"]*)"/>') do
        texts[key] = text:gsub("&amp;", "&")
    end
    return texts
end
local texts = readTranslations("en")
g_i18n = {getText = function(_, key) return assert(texts[key], key) end}

AdvancedDamageSystem = {}
ADS_Utils = {isHeadlessServer = function() return false end}
ADS_VehicleProfile = {getEngineFuelType = function(vehicle) return vehicle.fuel end}
ADS_Electrical = {getBatteryTemperatureC = function(vehicle) return vehicle.spec_AdvancedDamageSystem.batteryTempC end}
ADS_Main = {
    hud = {text = {normalSize = 0.010}, panelBackgroundRounded = "panel.dds", drawPanelBackground = function() end}
}
local server = true
g_currentMission = {time = 1000, isMasterUser = true, getIsServer = function() return server end}

local registered = {}
function addConsoleCommand(name, _, handler, instance)
    if name == "ads_startDebug" then
        registered[name] = function(...) return instance[handler](instance, ...) end
    end
end
dofile("scripts/ADS_Config.lua")
dofile("gui/hud/ADS_DebugPanel.lua")
dofile("scripts/ADS_ConsoleCommands.lua")

local panel, hud = ADS_DebugPanel, ADS_Main.hud
local startDebug = assert(registered.ads_startDebug)
local crank = {status = "IDLE"}
local spec = {effectRuntime = {ENGINE_HARD_START_MODIFIER = crank}, batterySoc = 0.51, batteryTempC = -15}
local vehicle = {
    isServer = true,
    fuel = "diesel",
    spec_AdvancedDamageSystem = spec,
    getFullName = function() return "Test Diesel" end,
    getIsADSExcluded = function() return false end,
    getIsMotorStarted = function(self) return self.started == true end
}
local currentVehicle = vehicle
g_localPlayer = {getCurrentVehicle = function() return currentVehicle end}
hud.vehicle = vehicle
panel.initialize(hud)
panel.setVisible(hud, true)
ADS_Config.DEBUG = false

server = false
startDebug("on")
assert(AdvancedDamageSystem.starterDebug == nil, "remote client cannot set a target")
server = true
vehicle.fuel = "petrol"
startDebug("on")
assert(AdvancedDamageSystem.starterDebug == nil, "only diesels are eligible")
vehicle.fuel = "diesel"

local function draw(elapsed)
    drawn = {}
    g_currentMission.time = g_currentMission.time + (elapsed or 100)
    panel.draw(hud)
end

startDebug("on")
assert(AdvancedDamageSystem.starterDebug == vehicle)
draw()
assert(drawn["DIESEL START DIAGNOSTICS"] and drawn["Ready"] and drawn["Waiting for a cranking sample"])
assert(drawn["51.0%"] and drawn["-15.0 °C"])
local basePanelHeight = hud.starterDebugCache.background.height
assert(not drawn["COMBUSTION"] and not drawn["FUEL SYSTEM"])

local attempt = {
    motorSoundIndex = 7, motorSoundFile = "data\\vehicles\\volvo\\fh16\\sounds\\fh16_loop.gls",
    elapsedMs = 3210, volts = 9.56, amps = 311, drag = 0.26,
    rpm = 93, targetRpm = 112, minimum = 85, turns = 4, catchRpm = 420,
    cylinders = 6, fireCount = 0, strokeCount = 12, fireRpm = 0, lastKickRpm = 0,
    engineC = -17, ambientC = -20, assist = 0.68, seal = 0.84,
    compressionRatio = 14.91, pressureBar = 34.8, minPressureBar = 30,
    intakeC = -18.3, retainedHeatC = 2.5, heatC = 7, glowC = 47,
    airC = 283, ignitionC = 340, marginC = -10, progress = 0.42,
    fuel = {
        kind = "commonRail", inferred = true, pump = 0.81, restriction = 0.34, air = 0.06,
        pressureBar = 225.4, minimumBar = 250, spray = 0.72, delivery = 0, ready = false,
        unburned = 0.12, penaltyC = 14.5
    },
    result = "LOW TEMP"
}
crank.status, crank.drive = "CRANKING", attempt
draw()
assert(drawn["Live readings"] and drawn["Low temperature"] and drawn["3.21 s"])
assert(drawn["Engine sound"] and drawn["#7  fh16_loop.gls"])
assert(drawn["9.56 V"] and drawn["93 / 112 rpm"] and drawn["85 rpm"] and drawn["42%"])
assert(drawn["34.8 / 30.0 bar abs"] and drawn["330.0 / 340.0 °C"] and drawn["-10.0 °C"])
assert(drawn["2.97 kW"] and drawn["4.00 rev"] and drawn["-18.3 °C"] and drawn["+2.5 °C"])
assert(drawn["COMBUSTION"] and drawn["6"] and drawn["0 / 12"] and drawn["+0 rpm"] and drawn["420 rpm"])
assert(drawn["51.0%"] and drawn["-15.0 °C"], "live attempt reads current battery state")
assert(#hud.starterDebugCache.rectangles >= 7, "track, fill and threshold marker")
assert(hud.starterDebugCache.background.height > basePanelHeight, "combustion and fuel each have a card")
assert(drawn["FUEL SYSTEM"] and drawn["Common Rail (inferred)"] and drawn["Unavailable"])
assert(drawn["225.4 / 250.0 bar"] and drawn["81%"] and drawn["34%"] and drawn["6%"])
assert(drawn["72%"] and drawn["0%"] and drawn["12%"] and drawn["+14.5 °C"])

attempt.result = "LOW FUEL PRESSURE"
draw()
assert(drawn["Low fuel pressure"] and drawn["Fuel pressure / minimum"])

attempt.result, attempt.rpm = "FIRING", 146
attempt.fireCount, attempt.strokeCount = 2, 14
attempt.fireRpm, attempt.lastKickRpm = 38, 22
draw()
assert(drawn["Intermittent firing"] and drawn["146 / 112 rpm"])
assert(drawn["2 / 14"] and drawn["+38 rpm"] and drawn["+22 rpm"])

attempt.result, attempt.runUp, attempt.idleRpm = "RUN UP", true, 650
attempt.rpm, attempt.starterRpm, attempt.amps = 480, 0, 0
draw()
assert(drawn["Running up to idle"] and drawn["Live readings"])
assert(drawn["Shaft / idle RPM"] and drawn["480 / 650 rpm"] and drawn["Starter RPM"] and drawn["0 rpm"])
assert(drawn["0 A"] and drawn["0.00 kW"] and not drawn["9.56 V"] and not drawn["85 rpm"],
    "run-up displays idle as the target and drops cranking-only readings")

attempt.result, attempt.elapsedMs, attempt.progress = "CATCH", 4250, 1
attempt.rpm, attempt.fireRpm, attempt.lastKickRpm = 624, 624, 39
attempt.fireCount, attempt.strokeCount = 16, 29
attempt.batterySoc, attempt.batteryTempC = 0.49, -15
attempt.fuel.pressureBar, attempt.fuel.delivery, attempt.fuel.ready = 290.5, 0.95, true
spec.starterDebugLast, crank.drive, crank.status = attempt, nil, "IDLE"
spec.batterySoc, vehicle.started = 0.48, true
draw()
assert(drawn["Last attempt: Engine caught"] and drawn["Engine running"] and drawn["4.25 s"])
assert(drawn["#7  fh16_loop.gls"], "last attempt keeps its motor selection")
assert(drawn["49.0%"] and not drawn["48.0%"], "terminal result keeps the sampled battery state")
assert(drawn["Available"] and drawn["290.5 / 250.0 bar"] and drawn["95%"], "last attempt keeps its fuel readings")
attempt.motorSoundIndex, attempt.motorSoundFile = 0, nil
draw()
assert(drawn["Standard game audio"] and not drawn["#7  fh16_loop.gls"])
assert(drawn["16 / 29"] and drawn["+624 rpm"] and drawn["+39 rpm"] and drawn["100%"],
    "last attempt keeps its combustion readings")
assert(drawn["624 / 650 rpm"] and drawn["0 A"] and not drawn["9.56 V"],
    "successful result retains the final run-up sample")
assert(attempt.result == "CATCH" and spec.batterySoc == 0.48, "draw is read-only")

local post = {strokes = 60, misses = 3, burned = 18, unburned = 2, fuel = {spray = 0.96, air = 0.012},
    heatC = 24.9, wallRiseC = 4.3, marginC = 51.8, rpm = 802, idleRpm = 800, elapsedMs = 2250, fireChance = 0.923}
spec.dieselAfterStart, attempt.afterStart = post, post
draw()
assert(drawn["POST-START COMBUSTION"] and drawn["Live readings  2.25 s"])
assert(drawn["802 / 800 rpm"] and drawn["57 / 60"] and drawn["92.3%"] and drawn["90.0%"])
assert(drawn["+4.3 °C"] and drawn["4.25 s"] and drawn["16 / 29"], "catch and running samples stay distinct")
post.stable, spec.dieselAfterStart = true, nil
draw()
assert(drawn["COMBUSTION STABLE"] and drawn["2.25 s"] and not drawn["Live readings  2.25 s"])

post.stable, post.timedOut, post.runningMs, post.elapsedMs = false, true, 10000, 9972
draw()
assert(drawn["POST-START TIMEOUT"] and drawn["10.00 s"] and not drawn["COMBUSTION STABLE"])
assert(not drawn["9.97 s"] and not drawn["Live readings  10.00 s"], "timeout keeps the final running time")

spec.starterDebugLast = {
    result = "STALLED", lastReason = "RUN UP", runUp = true, elapsedMs = 4400,
    rpm = 0, idleRpm = 650, starterRpm = 0, amps = 0, volts = 9.56
}
vehicle.started = false
draw()
assert(drawn["Last attempt: Engine stalled"] and drawn["Before stop: Running up to idle"] and drawn["4.40 s"])
assert(drawn["0 / 650 rpm"] and drawn["0 A"] and not drawn["9.56 V"],
    "stalled result retains the final run-up sample")

local aborted = {result = "RELEASED", lastReason = "LOW PRESSURE", elapsedMs = 140}
spec.starterDebugLast, vehicle.started = aborted, false
spec.depletedStarterPlayed = true
draw()
assert(drawn["Last attempt: Starter released"] and drawn["0.14 s"] and drawn["Battery depleted"])
assert(drawn["Before stop: Low pressure"])
assert(not drawn["9.56 V"], "partial attempt must not display values from the previous drive")
assert(not drawn["COMBUSTION"] and not drawn["FUEL SYSTEM"] and hud.starterDebugCache.background.height == basePanelHeight)

texts = readTranslations("ru")
for _, example in ipairs({
    {reason = "LOW PRESSURE", localized = "Перед остановкой: Мало давления"},
    {reason = "LOW TEMP", localized = "Перед остановкой: Мало тепла"},
    {reason = "LOW RPM", localized = "Перед остановкой: Мало оборотов"},
    {reason = "NO FUEL", localized = "Перед остановкой: Нет топлива"},
    {reason = "AIR LOCK", localized = "Перед остановкой: Воздушная пробка"},
    {reason = "LOW FUEL PRESSURE", localized = "Перед остановкой: Мало давления топлива"},
    {reason = "POOR SPRAY", localized = "Перед остановкой: Плохое распыление"},
    {reason = "FIRING", localized = "Перед остановкой: Отдельные вспышки"}
}) do
    aborted.lastReason = example.reason
    draw()
    assert(drawn["ДИАГНОСТИКА ЗАПУСКА ДИЗЕЛЯ"] and drawn["Последняя попытка: Стартер отпущен"])
    assert(drawn["0.14 с"] and drawn[example.localized])
end
assert(drawn["Эффективная степень сжатия"] < hud.text.normalSize * 0.95, "long captions fit the label column")

startDebug("off")
assert(AdvancedDamageSystem.starterDebug == nil and spec.starterDebugLast == nil and hud.starterDebugCache == nil)
draw()
assert(next(drawn) == nil)

startDebug()
spec.starterDebugLast = attempt
panel.onVehicleChanged(hud, nil)
hud.vehicle, currentVehicle = nil, nil
assert(AdvancedDamageSystem.starterDebug == nil and spec.starterDebugLast == nil)
startDebug("off")

print("Starter debug panel tests passed")
