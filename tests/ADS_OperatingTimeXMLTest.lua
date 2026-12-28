-- GIANTS Editor 10.5.0 returns the intact decimal text but wraps the
-- integer part through getXMLFloat. Simulate both paths independently.
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modIsLoaded = {}
MotorState = {ON = 1}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local wrap, hour = 4294967296, 3600000
local key = "vehicle.AdvancedDamageSystem"
local xml = {handle = {}}
function xml:getValue(path, fallback)
    local value = self.handle[path]
    if type(value) == "number" and value >= wrap then return value % wrap end
    if value == nil then return fallback end
    return value
end
function xml:hasProperty(path) return self.handle[path] ~= nil end
function xml:setValue(path, value) self.handle[path] = value end
function getXMLString(handle, path)
    if handle[path] ~= nil then return string.format("%.6f", handle[path]) end
end
function setXMLFloat(handle, path, value) handle[path] = value end

local function restore(ms, seconds, origin, oil, client)
    xml.handle = {
        ["vehicle#operatingTime"] = seconds,
        [key .. "#realOperatingTime"] = ms,
        [key .. "#serviceIntervalResetOperatingHours"] = origin,
        [key .. "#serviceIntervalUsesRealHours"] = true,
        [key .. ".consumables.motorOil#replacementHours"] = oil,
        [key .. "#ueyReferenceOperatingTime"] = 9421219840,
        [key .. "#redTapeReferenceOperatingTime"] = 9421219840,
        [key .. "#maintenanceTimer"] = 9421219840,
        [key .. "#pendingProgressTotalTime"] = 9421219840,
        [key .. "#pendingProgressElapsedTime"] = wrap
    }
    local v = {isServer = not client, operatingTime = 0, spec_AdvancedDamageSystem = {}}
    function v:getMotorState() return MotorState.ON end
    function v:setOperatingTime(value) self.operatingTime = value end
    ADS_Maintenance.initializeState(v)
    ADS_UsedVehicles.loadState(v, xml, key)
    local recovered = ADS_VehicleState.loadState(v, xml, key)
    ADS_Maintenance.loadState(v, xml, key, recovered)
    v.operatingTime = (seconds or 0) * 1000
    local spec = v.spec_AdvancedDamageSystem
    assert(spec.ueyReferenceOperatingTime == 9421219840 and spec.redTapeReferenceOperatingTime == 9421219840)
    assert(spec.maintenanceTimer == 9421219840 and spec.pendingProgressTotalTime == 9421219840)
    assert(spec.pendingProgressElapsedTime == wrap)
    return spec.realOperatingTime, recovered, v
end

for _, ms in ipairs({wrap - 256, wrap, wrap + 512, 9421219840, 50000 * hour}) do
    local actual, recovered = restore(ms, ms / 1000)
    assert(actual == ms and recovered == nil)
end

-- Original XML values: independent odometer rounding and both kinds of origin.
local function checkRepair(ms, seconds, wraps, origin, oil, expected)
    local actual, recovered, v = restore(ms, seconds, origin, oil)
    assert(actual == ms + wraps * wrap and recovered == wraps * wrap)
    local elapsed = ADS_Maintenance.getServiceIntervalElapsedHours(v)
    assert(math.abs(elapsed - expected) < 0.001, tostring(elapsed))
    ADS_VehicleState.updateOperatingTime(v, 360000)
    assert(math.abs(ADS_Maintenance.getServiceIntervalElapsedHours(v) - elapsed - 0.1) < 0.00001)
    ADS_VehicleState.saveState(v, xml, key)
    ADS_Maintenance.saveState(v, xml, key)
    local again, shift, loaded = restore(xml.handle[key .. "#realOperatingTime"], seconds + 360,
        xml.handle[key .. "#serviceIntervalResetOperatingHours"], oil)
    assert(shift == nil and again == actual + 360000)
    assert(math.abs(ADS_Maintenance.getServiceIntervalElapsedHours(loaded) - elapsed - 0.1) < 0.00001)
end
checkRepair(831285248, 9421220, 2, 2615.466309, 2615.466309, 1.5392)
checkRepair(1463791872, 5758759.5, 1, 401.032959, 1594.079468, 5.5759)
checkRepair(4151146240, 17036048, 3, 1148.937378, 4728.076660, 4.1588)
assert(restore(831285248, 9421225) == 831285248)
assert(restore(831285248, nil) == 831285248)
assert(restore(831285248, 9421220, nil, nil, true) == 831285248)
local _, _, manual = restore(831285248, 9421220, 200, 2615.466309)
assert(manual.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours == 200)

-- Even an exact wrap is ambiguous with IOT, including at the current 1x scale.
g_modIsLoaded.FS25_ingameTimeOperatingHours = true
for _, scale in ipairs({0.5, 1, 30}) do
    g_currentMission = {missionInfo = {timeScale = scale}}
    local real, shift, v = restore(1463791872, 5758759.5, 401.032959, 1594.079468)
    assert(real == 1463791872 and shift == nil)
    assert(v.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours == 401.032959)
    assert(restore(9421219840, 50000000) == 9421219840)
end
