-- Drivetrain diagnostics: pre-virtual external power, PTO demand, signed delta
-- and common-scale bar geometry. Run with a Lua 5.1+ host.

local assertionCount = 0
local function assertTrue(value, message)
    assertionCount = assertionCount + 1
    if not value then error(message) end
end
local function assertEqual(actual, expected, message)
    assertTrue(actual == expected, message .. ": got " .. tostring(actual))
end
local function assertNear(actual, expected, message)
    assertTrue(math.abs(actual - expected) < 0.000001, message)
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value)
        if result == nil or result ~= result or result == math.huge or result == -math.huge then
            result = tonumber(fallback) or 0
        end
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    hasCVTAddon = function(vehicle) return vehicle.spec_CVTaddon ~= nil end
}
MotorState = {ON = 1, STARTING = 2, OFF = 0}
local translations = {}
local function setLanguage(language)
    local file = assert(io.open("translations/l10n_" .. language .. ".xml", "r"))
    local xml = file:read("*a")
    file:close()
    translations = {}
    for key, value in string.gmatch(xml, '<text name="([^"]+)" text="([^"]*)"') do
        translations[key] = string.gsub(value, "&gt;", ">")
    end
end
setLanguage("en")
g_i18n = {getText = function(_, key) return assert(translations[key], "missing l10n: " .. key) end}
local ptoRequests = 0
PowerConsumer = {getTotalConsumedPtoTorque = function(object, _, _, ignoreTurnOnPeak)
    assertEqual(ignoreTurnOnPeak, true, "PTO demand ignores turn-on display amplification")
    ptoRequests = ptoRequests + 1
    local function sumTorque(consumer)
        local torque = consumer.getConsumedPtoTorque ~= nil and consumer:getConsumedPtoTorque(nil, true) or 0
        for _, implement in pairs(consumer.getAttachedImplements ~= nil and consumer:getAttachedImplements() or {}) do
            torque = torque + sumTorque(implement.object)
        end
        return torque
    end
    return sumTorque(object) * (object.ptoDemandScale or 1), 3
end,
getMaxPtoRpm = function(object)
    local function maxRpm(consumer)
        local rpm = consumer.getPtoRpm ~= nil and consumer:getPtoRpm() or 0
        for _, implement in pairs(consumer.getAttachedImplements ~= nil and consumer:getAttachedImplements() or {}) do
            rpm = math.max(rpm, maxRpm(implement.object))
        end
        return rpm
    end
    return maxRpm(object)
end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("gui/hud/ADS_DebugPanel.lua")
local function upvalue(fn, wanted)
    local index = 1
    while true do
        local name, value = debug.getupvalue(fn, index)
        if name == nil then error("missing upvalue: " .. wanted) end
        if name == wanted then return value end
        index = index + 1
    end
end
local buildView = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "buildDrivetrainDebugView")
local drawView = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "drawDrivetrainSection")

local vehicle = {
    isServer = true,
    motorState = MotorState.ON,
    vanillaLoad = 1,
    ptoRequestedTorque = 1.2,
    spec_powerConsumer = {ptoRpm = 600},
    spec_AdvancedDamageSystem = {dynamicMotorLoad = 0.5, avgDynamicMotorLoad = 0.48},
    motor = {
        lastMotorAvailableTorque = 1,
        lastMotorAppliedTorque = 0.8,
        lastMotorExternalTorque = 0.4,
        motorExternalTorque = 0.9,
        peakMotorPower = 250,
        externalTorqueVirtualMultiplicator = 3,
        rotSpeed = 200,
        getMotorRotSpeed = function(self) return self.rotSpeed end,
        getPtoMotorRpmRatio = function() return 3 end,
        getLastModulatedMotorRpm = function() return 1900 end,
        getGearRatio = function() return 22 end,
        maxRpm = 2200
    },
    getMotor = function(self) return self.motor end,
    getConsumedPtoTorque = function(self, _, ignoreTurnOnPeak)
        assertEqual(ignoreTurnOnPeak, true, "each consumer excludes virtual startup amplification")
        return self.ptoRequestedTorque, 3
    end,
    getPtoRpm = function(self) return self.ptoRequestedTorque > 0 and self.spec_powerConsumer.ptoRpm or 0 end,
    getAttachedImplements = function(self) return self.attachedImplements or {} end,
    getMotorState = function(self) return self.motorState end,
    getMotorLoadPercentage = function(self) return self.vanillaLoad end,
    getLastSpeed = function() return 8 end
}
local function metric(view, label)
    for _, row in ipairs(view.rows) do
        for _, entry in ipairs(row.entries or {}) do
            if entry.label == label then return entry.value end
        end
    end
    error("missing metric: " .. label)
end
local view = buildView(vehicle)
assertEqual(view.lineCount, #view.rows, "layout reserves every row")
assertEqual(view.rows[1].label, "motorLoad", "vanilla bar is first")
assertEqual(view.rows[2].label, "dynamicMotorLoad", "ADS bar is directly below vanilla")
assertEqual(metric(view, "ADS - game"), "-50.0 pp (-50.0%)", "negative difference is signed correctly")
assertEqual(metric(view, "Field addition"), "OFF | +0.0 pp", "inactive field compensation is explicit")
assertEqual(metric(view, "Released throttle"), "OFF | -0.0 pp", "inactive damping compensation is explicit")
assertEqual(metric(view, "External (actual)"), "80.0 kW / 108.8 hp", "power uses pre-virtual external torque")
assertEqual(metric(view, "External torque"), "0.400 kNm | 40.0%", "external share uses current physical available torque")
assertEqual(metric(view, "PTO demand"), "75.4 kW / 102.5 hp", "PTO demand uses the consumer's nominal shaft RPM")
assertEqual(metric(view, "PTO load"), "30.2%", "PTO load uses fixed engine power")
assertEqual(metric(view, "PTO reference"), "250.0 kW / 340.0 hp", "PTO reference has no extra power multiplier")
assertEqual(metric(view, "Torque load"), "80.0%", "raw load includes all applied torque without virtual scaling")
assertEqual(metric(view, "Available (actual)"), "200.0 kW / 272.0 hp", "available power uses actual physical RPM")
assertEqual(metric(view, "Physical RPM"), "1910 rpm", "physical RPM comes from rotation speed")
assertEqual(metric(view, "PTO engine RPM"), "1800 rpm", "PTO requirement is expressed at the motor")
assertEqual(metric(view, "Drive available"), "120.0 kW / 163.2 hp", "drive reserve excludes real external demand")
vehicle.motor.motorExternalTorque = 50
assertEqual(metric(buildView(vehicle), "External (actual)"), metric(view, "External (actual)"),
    "virtual external moment never changes measured consumption")
vehicle.vanillaLoad = 0.5
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.75
assertEqual(metric(buildView(vehicle), "ADS - game"), "+25.0 pp (+50.0%)", "positive difference remains meaningful")
vehicle.vanillaLoad = 0
assertEqual(metric(buildView(vehicle), "ADS - game"), "+75.0 pp (--)", "relative difference is unavailable at zero vanilla load")
vehicle.motor.lastMotorAvailableTorque = 0
assertEqual(metric(buildView(vehicle), "External torque"), "0.400 kNm | --", "share is unavailable at zero available moment")
vehicle.isServer = false
assertEqual(metric(buildView(vehicle), "External (actual)"), "Server only", "clients do not present unsynchronized torque as measured data")
assertEqual(metric(buildView(vehicle), "Physical RPM"), "Server only", "physical RPM is not inferred from client display RPM")
assertEqual(metric(buildView(vehicle), "Field addition"), "Server only", "clients do not infer unsynchronized compensation flags")
vehicle.isServer = true
vehicle.motor.lastMotorAvailableTorque = 1
vehicle.motorState = MotorState.OFF
local requestsBeforeStop = ptoRequests
view = buildView(vehicle)
assertEqual(metric(view, "External (actual)"), "0.0 kW / 0.0 hp", "shutdown ignores stale physical moment")
assertEqual(metric(view, "PTO demand"), "0.0 kW / 0.0 hp", "shutdown clears PTO demand")
assertEqual(ptoRequests, requestsBeforeStop, "shutdown does not query stale PTO consumers")
vehicle.motorState = MotorState.ON

-- Screenshot regression: shown 2097 RPM but physical 549 RPM. Nominal demand
-- must remain about 117 kW even though actual external power is only 30.5 kW.
vehicle.motor.lastMotorAvailableTorque = 0.59
vehicle.motor.lastMotorAppliedTorque = 0.59
vehicle.motor.lastMotorExternalTorque = 0.531
vehicle.motor.rotSpeed = 30.5 / 0.531
vehicle.motor.getLastModulatedMotorRpm = function() return 2097 end
vehicle.ptoRequestedTorque = 0.531 * 3
vehicle.spec_powerConsumer.ptoRpm = 700
view = buildView(vehicle)
assertEqual(metric(view, "External (actual)"), "30.5 kW / 41.5 hp", "measured power retains physical RPM")
assertEqual(metric(view, "PTO demand"), "116.8 kW / 158.8 hp", "nominal demand is not understated by physical RPM")
assertEqual(metric(view, "Physical RPM"), "549 rpm", "physical RPM mismatch is visible")
assertEqual(metric(view, "Shown RPM / max."), "2097 / 2200 rpm", "display RPM stays separate")
assertEqual(metric(view, "PTO engine RPM"), "2100 rpm", "required PTO engine RPM stays separate")
assertEqual(metric(view, "Torque load"), "100.0%", "raw full load can be compared to the modulated bar")
vehicle.motor.rotSpeed = 2097 * math.pi / 30
assertEqual(metric(buildView(vehicle), "PTO demand"), metric(view, "PTO demand"), "demand is independent of physical RPM")
vehicle.ptoDemandScale = 1.5
assertEqual(metric(buildView(vehicle), "PTO demand"), "175.2 kW / 238.2 hp", "ADS aggregate torque modifier is retained")
vehicle.ptoDemandScale = nil

-- Sum each consumer's own nominal RPM, including nested attachments.
vehicle.ptoRequestedTorque = 1.2
vehicle.spec_powerConsumer.ptoRpm = 600
local secondConsumer = {
    spec_powerConsumer = {ptoRpm = 1000},
    getConsumedPtoTorque = function() return 0.6, 5 end,
    getPtoRpm = function() return 1000 end
}
local ptoAdapter = {
    getAttachedImplements = function() return {{object = secondConsumer}} end
}
ptoAdapter.getInputPowerTakeOffs = function() return {{connectedOutput = {}, connectedVehicle = vehicle}} end
secondConsumer.getInputPowerTakeOffs = function() return {{connectedOutput = {}, connectedVehicle = ptoAdapter}} end
vehicle.attachedImplements = {{object = ptoAdapter}}
assertEqual(metric(buildView(vehicle), "PTO demand"), "138.2 kW / 188.0 hp", "different shaft RPMs are summed as power, not torque times maximum RPM")
secondConsumer.spec_powerConsumer.ptoRpm = nil
assertEqual(metric(buildView(vehicle), "PTO demand"), "138.2 kW / 188.0 hp", "custom consumer can provide nominal RPM via its getter")
secondConsumer.getPtoRpm = nil
assertEqual(metric(buildView(vehicle), "PTO demand"), "--", "unknown nominal RPM is not guessed")
vehicle.attachedImplements = nil
vehicle.ptoRequestedTorque = 0
assertEqual(metric(buildView(vehicle), "PTO demand"), "0.0 kW / 0.0 hp", "inactive consumer contributes no nominal power")
vehicle.ptoRequestedTorque = 1.2
vehicle.vanillaLoad = 1
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoad = 1.15
vehicle.spec_CVTaddon = {CVTdamage = 10, forDBL_highpressure = 1}
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition = 0.1
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation = 0.25
view = buildView(vehicle)
assertEqual(metric(view, "CVT damage"), "10.000%", "CVT diagnostics remain visible")
assertEqual(metric(view, "Field addition"), "ON | +10.0 pp", "field flag shows the applied addition")
assertEqual(metric(view, "Released throttle"), "ON | -25.0 pp", "released-throttle flag shows the applied reduction")

local commands, rectangles
getTextWidth = function(size, value) return #value * size * 0.28 end
local context = {x = 0.2, topY = 0.8, width = 0.58, lineHeight = 0.012, textSize = 0.0082,
    queueText = function(x, y, size, value, color, bold)
        commands[#commands + 1] = {x = x, y = y, size = size, text = value, color = color, bold = bold}
    end,
    queueRectangle = function(x, y, width, height, color)
        rectangles[#rectangles + 1] = {x = x, y = y, width = width, height = height, color = color}
    end}
for _, language in ipairs({"en", "ru"}) do
    setLanguage(language)
    view = buildView(vehicle)
    commands, rectangles = {}, {}
    drawView(context, view)
    assertEqual(#rectangles, 8, "load bars and two compensation lights are rendered")
    for index = 7, 8 do
        assertTrue(rectangles[index].color[2] > rectangles[index].color[1]
            and rectangles[index].color[2] > rectangles[index].color[3], "active compensation light is green")
    end
    assertNear(rectangles[1].x, rectangles[4].x, "bar origins align")
    assertNear(rectangles[1].width, rectangles[4].width, "bar scales match")
    assertNear(rectangles[1].y - rectangles[4].y, context.lineHeight, "bars are stacked one row apart")
    assertNear(rectangles[2].width / rectangles[1].width, 1 / 1.5, "100% occupies two thirds of the shared scale")
    assertNear(rectangles[5].width / rectangles[4].width, 1.15 / 1.5, "115% does not saturate the ADS bar")
    for _, command in ipairs(commands) do
        assertTrue(command.x >= context.x
            and command.x + getTextWidth(command.size, command.text) <= context.x + context.width + 0.000001,
            language .. " text fits the panel")
    end
end
setLanguage("en")
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition = 0
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation = 0
commands, rectangles = {}, {}
drawView(context, buildView(vehicle))
assertNear(rectangles[7].color[2], 0.66, "inactive field light is grey")
assertNear(rectangles[8].color[2], 0.66, "inactive damping light is grey")
print(string.format("ADS_DrivetrainDebugTest: %d assertions passed", assertionCount))
