-- Run the specialization's warning selection without registering GIANTS callbacks.
dofile("scripts/ADS_Config.lua")
local file = assert(io.open("scripts/core/ADS_Specialization.lua", "r"))
local source = file:read("*a")
file:close()
local function section(first, last)
    local start = assert(source:find(first, 1, true))
    return source:sub(start, assert(source:find(last, start, true)) - 1)
end
local function no() return false end
local function yes() return true end
AdvancedDamageSystem = {getIsElectricVehicle = no, hasCVTTransmission = no}
local sync = assert(loadstring(section("local warningPreferences", "function AdvancedDamageSystem.isFiniteNumber")
    .. section("local centerSymptoms", "function AdvancedDamageSystem:onUpdate(")
    .. "return syncBlinkingWarning"))()
local vehicle = {
    isClient = true, getIsActiveForInput = yes, getIsAIActive = no, isUnderService = no,
    getIsMotorStarted = yes, spec_AdvancedDamageSystem = {engineTemperature = 1},
    spec_motorized = {motor = {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}}
}
local shown
g_localPlayer = {getCurrentVehicle = function() return vehicle end}
g_i18n = {getText = function(_, key) return key end}
ADS_Utils = {
    showWarningKey = function(key) shown = key end,
    showWarning = function(message) shown = message end
}
ADS_Electrical = {areBatteryTerminalsDisconnected = yes}
ADS_VehiclePerformance = {
    EffectRegistry = {stall = true},
    resolveEffect = function() return {metadata = {message = "stall"}} end,
    getImplementWarningMessage = function(_, faults, restrictions)
        if restrictions then return "blocked" end
        if faults then return "implementFault" end
    end
}
local function expect(key)
    shown = nil
    sync(vehicle, 100)
    assert(shown == key, "expected " .. tostring(key) .. ", got " .. tostring(shown))
end
local hud = ADS_Config.HUD
ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = false
assert(not AdvancedDamageSystem.getWarningMessagesEnabled())
expect("ads_battery_terminals_disconnected_warning")
hud.RESTRICTION_WARNINGS = false
expect("ads_spec_cold_engine_message")
hud.OPERATION_WARNINGS = false
expect("stall")
expect(nil) -- existing repeat suppression
ADS_VehiclePerformance.EffectRegistry = {}
expect("implementFault")
hud.FAULT_WARNINGS = false
ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = true
expect(nil)
ADS_Electrical.areBatteryTerminalsDisconnected = no
hud.RESTRICTION_WARNINGS = true
expect("blocked")

-- Only presentation changes. The same effect metadata feeds side notices.
hud.FAULT_WARNINGS = true
local performance = ADS_VehiclePerformance
local metadata = {}
performance.EffectRegistry = {failure = true}
performance.resolveEffect = function() return {metadata = metadata} end
local function checkFault(key, symptom)
    metadata.message = key
    expect("ads_symptom_" .. symptom)
    assert(metadata.message == key and vehicle.spec_AdvancedDamageSystem.lastBlinkingWarningMessage == key)
end
checkFault("ads_breakdowns_ecu_malfunction_stage4_message", "noStart")
checkFault("ads_breakdowns_engine_jam_stage1_message", "noCrank")
checkFault("ads_breakdowns_turbocharger_wear_stage4_description", "noStart")
checkFault("ads_breakdowns_hydraulic_hose_burst_message", "pressure")
expect(nil)
performance.EffectRegistry = {}
for _, failure in ipairs({"meter_jammed", "mechanical_meter_drive_broken", "electric_meter_drive_failed",
    "hydraulic_meter_drive_failed", "mechanical_fan_failed", "hydraulic_fan_failed", "distribution_failed"}) do
    performance.getImplementWarningMessage = function() return "ads_breakdowns_seed_" .. failure .. "_message" end
    expect("ads_symptom_sowing")
end
performance.getImplementWarningMessage = function() return "dismantled:filter", "Missing filter" end
expect("Missing filter")
