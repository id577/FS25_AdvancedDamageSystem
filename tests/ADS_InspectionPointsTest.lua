-- Manual inspection points: applicability, fallback, clamping, separation, catalog passthrough, cache.
-- Run: python tests/run_tests.py ADS_InspectionPointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {hasStoreCategory = function() return false end, getVehicleCapabilities = function() return {} end}
local catalog = {}
ADS_VehicleProfile = {
    getCatalogValue = function(_, path) return catalog[path] end,
    getFluidCapacityFamily = function() return "other" end
}
local notApplicable = {}
ADS_Consumables = {isConsumableApplicable = function(_, key) return not notApplicable[key] end}
localToLocal = function(_, _, x, y, z) return x, y, z end
localToWorld = function(_, x, y, z) return x, y, z end
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints

local function newVehicle(size, requiresBlowOut)
    return {rootNode = 1, size = size, getIsADSExcluded = function() return false end,
        spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = requiresBlowOut}}}
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end
local config = ADS_Config.SERVICE_POINTS
local size = {width = 2.4, height = 3, length = 5, widthOffset = 0.1, heightOffset = 0.2, lengthOffset = -0.3}

-- Not ready vehicles have no points.
assert(S.getPointInfo({rootNode = 1, spec_AdvancedDamageSystem = {}}, "airFilter") == nil, "vehicle without specs is not ready")

-- Applicability: radiator and air intake follow requiresBlowOut, the others the consumable rule.
local noBlowOut = newVehicle(size, false)
assert(S.getPointInfo(noBlowOut, "radiator").applicable == false, "radiator hidden without blow-out")
assert(S.getPointInfo(noBlowOut, "airIntake").applicable == false, "air intake hidden without blow-out")
assert(S.getInspectionPointOffset(noBlowOut, "radiator") == nil, "inapplicable point has no HUD offset")
assert(S.getPointInfo(noBlowOut, "airFilter").applicable == true, "air filter follows the consumable rule")
local blowOut = newVehicle(size, true)
assert(S.getPointInfo(blowOut, "radiator").applicable == true and S.getPointInfo(blowOut, "airIntake").applicable == true)
notApplicable.chassisLubrication = true
S.resetGeometryCache()
assert(S.getPointInfo(blowOut, "chassisLubrication").applicable == false, "lubrication follows the consumable rule")
notApplicable.chassisLubrication = nil
S.resetGeometryCache()

-- Fallback: every point is inside the body, below the height cap and clear of the others.
local minSeparation = config.POINT_MIN_SEPARATION
local fallbackKeys = {}
for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
    if S.isHarvestLubricationPointKey(key) then
        assert(S.getInspectionPointOffset(blowOut, key) == nil, key .. " requires a harvester profile")
    elseif key == "ptoLubrication" then
        assert(S.getInspectionPointOffset(blowOut, key) == nil, key .. " requires a tractor with a PTO")
    else
        fallbackKeys[#fallbackKeys + 1] = key
    end
end
local function check(vehicle, label)
    local positions = {}
    for _, key in ipairs(S.DRAIN_KEYS) do
        local marker = S.getInspectionFluidOffset(vehicle, key)
        if marker then positions[#positions + 1] = {key, marker} end
    end
    local fluidCount = #positions
    for _, key in ipairs(fallbackKeys) do
        local info = S.getPointInfo(vehicle, key)
        assert(info ~= nil and info.marker ~= nil, label .. ": " .. key .. " has a marker")
        assert(info.source == "fallback", label .. ": " .. key .. " uses the fallback")
        local m, s = info.marker, vehicle.size
        assert(m[1] >= s.widthOffset - s.width / 2 - 1e-9 and m[1] <= s.widthOffset + s.width / 2 + 1e-9, label .. ": width " .. key)
        assert(m[3] >= s.lengthOffset - s.length / 2 - 1e-9 and m[3] <= s.lengthOffset + s.length / 2 + 1e-9, label .. ": length " .. key)
        assert(m[2] <= s.heightOffset + config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-9, label .. ": height cap " .. key)
        if info.applicable then positions[#positions + 1] = {key, m} end
    end
    for i = 1, #positions do
        for j = i + 1, #positions do
            local a, b = positions[i][2], positions[j][2]
            local d = math.sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2 + (a[3]-b[3])^2)
            assert(d >= minSeparation - 1e-9, string.format("%s: %s and %s are %.3f m apart", label, positions[i][1], positions[j][1], d))
        end
    end
    return fluidCount
end
check(blowOut, "default body")
S.resetGeometryCache()

-- Fallback values are fractions of the body size.
local info = S.getPointInfo(blowOut, "battery")
local f = config.POINT_FALLBACK.battery
if info.shifts.separation == 0 and info.shifts.width == 0 and info.shifts.height == 0 then
    assert(near(info.marker[1], size.widthOffset + size.width * f[1]) and near(info.marker[3], size.lengthOffset + size.length * f[3]),
        "fallback uses body fractions")
end

-- Tall body: the height cap applies and is reported.
local tall = newVehicle({width = 3, height = 6, length = 8, widthOffset = 0, heightOffset = 0, lengthOffset = 0}, true)
check(tall, "tall body")
assert(S.getPointInfo(tall, "airFilter").marker[2] <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-9)
assert(S.getPointInfo(tall, "airFilter").shifts.height < 0, "height shift is reported")

-- Tiny body: points stay in the body even when separation cannot be met.
local tiny = newVehicle({width = 0.4, height = 1, length = 0.6, widthOffset = 0, heightOffset = 0, lengthOffset = 0}, true)
for _, key in ipairs(fallbackKeys) do
    local m = S.getPointInfo(tiny, key).marker
    assert(math.abs(m[1]) <= 0.2 + 1e-9 and math.abs(m[3]) <= 0.3 + 1e-9, "tiny body clamp " .. key)
end

-- Fluid points never move.
local fluidBefore = S.getInspectionFluidOffset(blowOut, "motorOil")
S.resetGeometryCache()
S.getPointInfo(blowOut, "airFilter")
local fluidAfter = S.getInspectionFluidOffset(blowOut, "motorOil")
assert(fluidBefore[1] == fluidAfter[1] and fluidBefore[2] == fluidAfter[2] and fluidBefore[3] == fluidAfter[3], "fluid point unchanged")

-- Catalog markers pass through untouched, even outside the clamp limits.
catalog["servicePoints.batteryMarker"] = {9, 9, 9}
S.resetGeometryCache()
local cat = S.getPointInfo(blowOut, "battery")
assert(cat.source == "catalog" and cat.marker[1] == 9 and cat.marker[2] == 9 and cat.marker[3] == 9, "catalog marker passthrough")
assert(S.getInspectionPointOffset(blowOut, "battery")[1] == 9)
catalog["servicePoints.batteryMarker"] = nil

-- Cache: stable until reset.
S.resetGeometryCache()
local first = S.getPointInfo(blowOut, "radiator")
assert(S.getPointInfo(blowOut, "radiator") == first, "cached entry is reused")
config.POINT_FALLBACK.radiator = {0.1, 0.5, 0.1}
assert(S.getPointInfo(blowOut, "radiator") == first, "config change waits for reset")
S.resetGeometryCache(blowOut)
assert(S.getPointInfo(blowOut, "radiator") ~= first, "reset rebuilds the entry")

-- Drift: the HUD lists exactly the keys the service point module knows.
local file = assert(io.open("gui/hud/ADS_ServicePointHud.lua", "rb"))
local hud = file:read("*a"); file:close()
for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
    local block = hud:match("%f[%w]" .. key .. "%s*=%s*(%b{})")
    assert(block ~= nil and block:find("inspectionPoint%s*=%s*true"), "HUD defines inspection point " .. key)
    assert(hud:find('"' .. key .. '"', 1, true), "HUD manualPointKeys lists " .. key)
end
print("ADS inspection points: applicability, fallback, clamp, separation, catalog, cache and HUD key drift passed")
