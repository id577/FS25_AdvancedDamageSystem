-- NEXAT carrier: bundled service points stay on the frame, outside the module bay.
-- Run: python tests/run_tests.py ADS_NexatServicePointsTest.lua
g_currentModDirectory, g_currentModName, g_time, g_screenAspectRatio = "", "ADS_TEST", 0, 16/9
dofile("scripts/ADS_Config.lua")
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
local KEY = "pdlc_nexatPack:vehicles/nexat/widespanVehicle/widespanVehicle.xml"
ADS_VehicleCatalog = {vehicles = {}}
dofile("scripts/core/catalog/selfPropelled.lua")
local entry = assert(ADS_VehicleCatalog.vehicles[KEY], "NEXAT catalog entry")
local points = entry.features.servicePoints

-- The real key builder must find the entry by the DLC environment and path.
dofile("scripts/core/ADS_VehicleProfile.lua")
g_modsDirectory, g_baseDirectory = "C:/mods/", "C:/game/"
local dlc = "C:/game/pdlc/nexatPack/"
assert(ADS_VehicleProfile.getCatalogKey({customEnvironment = "pdlc_nexatPack", baseDirectory = dlc,
    configFileName = dlc .. "vehicles/nexat/widespanVehicle/widespanVehicle.xml"}) == KEY:lower(), "DLC key")
assert(ADS_VehicleProfile.getCatalogKey({customEnvironment = "pdlc_nexatPack", baseDirectory = dlc,
    configFileName = dlc .. "vehicles/nexat/nexco/nexco.xml"}) ~= KEY:lower(), "modules keep their own points")

AdvancedDamageSystem = {hasStoreCategory = function() return false end, getVehicleCapabilities = function() return {} end}
ADS_VehicleProfile = {
    getCatalogValue = function(vehicle, path) return not vehicle.plain and points[path:match("^servicePoints%.(.+)$")] or nil end,
    getFluidCapacityFamily = function() return "heavyTractor" end,
    getTractorServicePosition = function() end,
    getFrontCoolingPosition = function() end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
localToLocal = function(_, _, x, y, z) return x, y, z end
localToWorld = function(_, x, y, z) return x, y, z end
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
-- Wheels give the vehicle inferred tractor geometry, as in the game: a point
-- without its own catalog value would silently return to the inferred position.
local wheels = {}
for _, at in ipairs({{2.28, 7.4}, {-2.28, 7.4}, {2.28, -7.4}, {-2.28, -7.4}}) do
    wheels[#wheels + 1] = {node = 1, physics = {positionX = at[1], positionY = 1.15, positionZ = at[2], radius = 1.1}}
end
local function newVehicle(plain)
    return {spec_motorized = {}, spec_wheels = {wheels = wheels}, rootNode = 1, plain = plain, size = {width = 6, height = 3.4, length = 17}, getIsADSExcluded = function() return false end,
        spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}}}
end
local nexat = newVehicle()

local placed = {}
local function add(name, actual, expected)
    assert(actual ~= nil, name .. " exists")
    for axis = 1, 3 do assert(math.abs(actual[axis] - expected[axis]) < 1e-9, name .. " uses the bundled position") end
    placed[#placed + 1] = {name, actual}
end
local marker, reach = S.getInspectionOffset(nexat)
assert(marker == reach, "the main marker and its interaction share one position")
add("main", marker, points.inspectionMarker)
for _, key in ipairs({"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"}) do
    add(key .. " check", S.getInspectionFluidOffset(nexat, key, true), points[key .. "Fill"])
    local outlet, plug = S.getDrainInteractionOffset(nexat, key)
    add(key .. " drain", outlet, points[key .. "Drain"])
    local stream = S.getDrainOutletOffset(nexat, key)
    for axis = 1, 3 do
        assert(plug[axis] == outlet[axis], key .. " drain reach")
        assert(stream[axis] == outlet[axis], key .. " flows out at the drain")
    end
end
for _, key in ipairs({"battery", "airFilter", "airIntake", "radiator", "hitchLubrication", "chassisLubrication"}) do
    add(key, S.getInspectionPointOffset(nexat, key), points[key .. "Marker"])
end

-- Filters have no catalog field: they come from the bundled editor profile.
local file = assert(io.open("xml/servicePoints.xml"))
local xml = file:read("*a")
file:close()
local model = assert(xml:match('<model key="' .. KEY:lower():gsub("%p", "%%%0") .. '" variant="%*">(.-)</model>'), "NEXAT filters")
for _, key in ipairs({"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
    local first
    for _, role in ipairs({"body", "marker", "reach"}) do
        local x, y, z = model:match('id="filter/' .. key .. "/" .. role .. '" anchor="root" x="([^"]+)" y="([^"]+)" z="([^"]+)"')
        local offset = {assert(tonumber(x), key .. " " .. role), tonumber(y), tonumber(z)}
        if first == nil then first = offset; add(key, offset, offset) end
        for axis = 1, 3 do assert(offset[axis] == first[axis], key .. " roles share one position") end
    end
end

-- The bay is enclosed by the beam (inner wall x = 0.79) and the end frames (|z| = 6.5).
local function inBay(p) return p[1] < 0.79 and math.abs(p[3]) < 6.5 end
local config = ADS_Config.SERVICE_POINTS
for i, a in ipairs(placed) do
    local p = a[2]
    assert(not inBay(p), a[1] .. " stays out of the module bay")
    assert(p[2] >= 1.4 and p[2] <= 2.1, a[1] .. " is reachable from the ground")
    for j = i + 1, #placed do
        local q = placed[j][2]
        local d = math.sqrt((p[1] - q[1])^2 + (p[2] - q[2])^2 + (p[3] - q[3])^2)
        assert(d >= config.POINT_MIN_SEPARATION, a[1] .. " and " .. placed[j][1] .. " overlap")
    end
end

-- Without the entry the main point falls back to the middle of the bay.
assert(inBay((S.getInspectionOffset(newVehicle(true)))), "the size-based main point is the reported bug")
print("NEXAT service points: " .. #placed .. " checked")
