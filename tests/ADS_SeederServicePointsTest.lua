-- Seed drill field access: actual catalog profiles, wrench membership and visual findings.
g_currentModDirectory, g_currentModName = "", "ADS_TEST"
math.clamp = function(x, lo, hi) return math.min(hi, math.max(lo, x)) end
AdvancedDamageSystem = {STATUS = {READY = 1, INSPECTION = 2, MAINTENANCE = 3, REPAIR = 4, BROKEN = 5}, getVehicleCapability = function() return false end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
for _, file in ipairs({"seeders", "planters", "rootCrops", "tillage"}) do
    dofile("scripts/core/catalog/" .. file .. ".lua")
end
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local S, M = ADS_ServicePoints, ADS_Maintenance
local function drill(file, seeding)
    local v = {rootNode = 1, configFileName = file, size = {width = 3, length = 5, height = 2},
        spec_foldable = {}, getIsUnfolded = function(self) return not self.folded end,
        spec_AdvancedDamageSystemImplement = {components = {}, implementCapabilities = {
            seeding = seeding, tillageProfile = seeding.preparation or "none", hasHydraulicLines = true,
            hasJointLubrication = true, hasRotatingSoilBearings = seeding.opener == "disc"}}}
    for _, component in ipairs(ADS_Components.getApplicableComponents(v)) do
        v.spec_AdvancedDamageSystemImplement.components[component.id] = {}
    end
    return v
end

local function verify(v)
    local all = {}
    local function add(id, marker)
        assert(marker and marker[2] > 0 and marker[2] <= 2.2, v.configFileName .. " height " .. id)
        for key, other in pairs(all) do
            local d2 = (marker[1] - other[1])^2 + (marker[2] - other[2])^2 + (marker[3] - other[3])^2
            assert(d2 >= ADS_Config.SERVICE_POINTS.POINT_MIN_SEPARATION^2 - 1e-6,
                v.configFileName .. " " .. id .. " overlaps " .. key .. " folded=" .. tostring(v.folded))
        end
        all[id] = marker
    end
    add("inspection", S.getInspectionOffset(v))
    add("fasteners", S.getImplementFastenersOffset(v))
    local chain = S.getLubricationPointOffset(v, "implementChainLubrication")
    if chain then add("chain", chain) end
    local seeding = v.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding
    if seeding.isFrontHopper or seeding.isCombined then
        local bearing = S.getLubricationPointOffset(v, "implementBearingLubrication")
        local joint = S.getLubricationPointOffset(v, "implementJointLubrication")
        if seeding.isCombined then
            -- Reserve the existing implement points. Their position relative to
            -- each other can depend on folding nodes outside this fixture.
            all.bearing, all.pivot = bearing, joint
        else
            if bearing then add("bearing", bearing) end
            if joint then add("pivot", joint) end
        end
    end
    local zones = M.getInspectionZones(v)
    for _, zone in ipairs(zones) do
        add(zone.id, S.getInspectionZoneOffset(v, zone.id))
        assert(S.getInspectionZoneOffset(v, zone.id) == all[zone.id])
    end
    table.sort(zones, function(a, b) return a.components[1].id < b.components[1].id end)
    for _, zone in ipairs(zones) do
        if zone.components[1].assemblyId == "implementSeeding" then
            assert(#zone.components == 1 and zone.id ~= "implementWorkingTools")
            local x = math.max(0, math.abs(all[zone.id][1] - (v.size.widthOffset or 0)) - v.size.width / 2)
            local z = math.max(0, math.abs(all[zone.id][3] - (v.size.lengthOffset or 0)) - v.size.length / 2)
            assert(math.sqrt(x * x + z * z) < ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.WORK_ZONE - 0.75,
                v.configFileName .. " work radius " .. zone.id)
            local id = zone.components[1].id
            local finding = S.getFindingOffset(v, id)
            add("finding " .. id, finding)
            assert(math.abs(finding[1] - all[zone.id][1]) < 0.6, "finding beside " .. id)
        end
    end
    return all
end

-- Transport dimensions from the base game XML (width, length, height, Z offset, optional X offset).
local sizes = {
    aquilaDrive400 = {3.05, 8.8, 2.75, 0.05},
    citan15001C = {3, 10.5, 3.6, 0.9},
    precea4500 = {3.45, 3, 3.5, -0.8},
    omega6000FL = {3.4, 9.7, 3.45, 0.05},
    seeder1500 = {4.7, 5.35, 2.55, -0.05},
    matrix1800 = {2.8, 2.1, 3.2, -0.97},
    avatar1225 = {3.05, 8.75, 4.1, 2.25},
    maestro2450SV = {3.3, 7.8, 4.05, 0.8},
    maestro975RX = {6.5, 2.7, 2.6, -0.22},
    versa = {3.05, 2.35, 2, -0.22},
    planter4900 = {3.7, 14.6, 3.6, 3.25},
    ultima800 = {3.75, 11.7, 4.25, -0.03},
    btfr6030 = {6.3, 4.5, 2.7, -0.73},
    espro6000RC = {3.05, 9.6, 3.3, -0.3},
    maxima3TIL = {3.25, 2.5, 2.85, -0.2},
    optimaRS9m = {11, 3.05, 2.45, 0.08, 0.72},
    solitair12 = {3, 6.8, 3.85, 0.15},
    proTil4TX = {3.1, 7.42, 3.5, 0.01},
    tForcePlus950 = {3, 10.65, 4.15, 0.64},
    aerosemVT5000DD = {3, 7.3, 2.95, -0.07},
    velox300_12 = {5.9, 2.85, 1.5, -0.05},
    fenix3000 = {3, 8.7, 2.7, 0.12},
}
local count = 0
for key, model in pairs(ADS_VehicleCatalog.vehicles) do
    local seeding = model.features and model.features.seeding
    if seeding and not seeding.isFrontHopper and not seeding.isCombined then
        count = count + 1
        local v = drill(key:gsub("^basegame:", ""), seeding)
        local size = sizes[key:match("([^/]+)%.xml$")]
        if size then
            v.size = {width = size[1], length = size[2], height = size[3], lengthOffset = size[4], widthOffset = size[5]}
        end
        local points = verify(v)
        local marker = model.features.servicePoints.seedOpenersMarker
        assert(points.seedOpeners[1] == marker[1] and points.seedOpeners[3] == marker[3], key)
        assert((points.seedFan ~= nil) == (seeding.fanDrive ~= "none"))
        assert((points.seedMeter ~= nil) == (seeding.meterDrive ~= "none"))
        assert((points.seedMeterDrive ~= nil) == (seeding.meterDrive ~= "none"))
        assert((points.seedDistribution ~= nil) == (seeding.delivery == "pneumatic"))
        if key:find("seeder1500") then
            assert(points.chain[1] > 1.8 and points.seedMeterDrive[1] == points.chain[1])
        end
        v.folded = true
        local transport = verify(v)
        assert(math.abs(transport.seedOpeners[1] - (v.size.widthOffset or 0)) <= v.size.width / 2)
        v.folded = false
        assert(S.getInspectionZoneOffset(v, "seedOpeners")[1] == marker[1])
    end
end
assert(count >= 22)

-- A fitted broadcast seeding kit adds to the original tool bank. Finer uses a
-- separate seed source, so only its distribution pipes are serviced here.
do
    local oldWorkAreaType, oldStoreManager = WorkAreaType, g_storeManager
    WorkAreaType = {SOWINGMACHINE = 1, CULTIVATOR = 2, ROLLER = 3, WEEDER = 4}
    local function combined(path, size, tool, category, tillageProfile, hasHopper, optionalKit)
        g_storeManager = {getItemByXMLFilename = function() return {categoryName = category} end}
        local function vehicle(hasKit)
            local v = {rootNode = 1, configFileName = "data/vehicles/" .. path .. ".xml",
                configurations = optionalKit and {vehicleType = hasKit and 2 or 1} or {},
                spec_AdvancedDamageSystemImplement = {},
                spec_foldable = {hasFoldingParts = true}, getIsUnfolded = function(self) return not self.folded end,
                spec_workArea = {workAreas = {{type = WorkAreaType[tool:upper()]}}},
                size = {width = size[1], length = size[2], height = size[3], lengthOffset = size[4]}}
            v["spec_" .. tool] = {}
            if hasKit then
                v.spec_sowingMachine = {}
                table.insert(v.spec_workArea.workAreas, {type = WorkAreaType.SOWINGMACHINE})
            end
            ADS_ImplementState.initializeState(v)
            ADS_VehicleProfile.refreshCatalog(v)
            ADS_ImplementState.detectCapabilities(v)
            local spec = v.spec_AdvancedDamageSystemImplement
            spec.components = {}
            for _, component in ipairs(ADS_Components.getApplicableComponents(v)) do
                spec.components[component.id] = {}
            end
            return v, spec.implementCapabilities
        end
        local fitted, caps = vehicle(true)
        assert(caps.seeding and caps.seeding.isCombined and caps.tillageProfile == tillageProfile, path)
        for _, folded in ipairs({false, true}) do
            fitted.folded = folded
            local points = verify(fitted)
            assert(points.implementWorkingTools and points.seedDistribution, path)
            assert(not points.seedOpeners and not points.seedRowUnits, path)
            assert((points.seedMeter ~= nil) == hasHopper and (points.seedMeterDrive ~= nil) == hasHopper, path)
            assert((points.seedFan ~= nil) == hasHopper, path)
            for _, id in ipairs({"seedMeter", "seedMeterDrive", "seedFan", "seedDistribution"}) do
                local point = points[id]
                if point and folded then
                    assert(math.abs(point[1]) <= size[1] * 0.5
                        and math.abs(point[3] - (size[4] or 0)) <= size[2] * 0.5, path .. " folded " .. id)
                elseif point and id ~= "seedMeterDrive" then
                    local marker = ADS_VehicleProfile.getCatalogValue(fitted, "servicePoints." .. id .. "Marker")
                    assert(marker and point[1] == marker[1] and math.abs(point[3] - marker[3]) < 0.4,
                        path .. " " .. id .. " stays by its mechanism")
                end
            end
        end
        if optionalKit then
            local plain, plainCaps = vehicle(false)
            assert(plainCaps.seeding == nil and plainCaps.tillageProfile == caps.tillageProfile, path)
            assert(S.getInspectionZoneOffset(plain, "implementWorkingTools"), path)
            for _, id in ipairs({"seedOpeners", "seedRowUnits", "seedMeter", "seedMeterDrive", "seedFan", "seedDistribution"}) do
                assert(S.getInspectionZoneOffset(plain, id) == nil, path .. " without seed kit has " .. id)
            end
        end
    end
    combined("dalbo/powerchain800/powerchain800", {3.3, 10.3, 4}, "cultivator", "discHarrows", "discHarrow", true, true)
    combined("dalbo/maxiroll630Greenline/maxiroll630Greenline", {2.6, 4.7, 3.5, 1.155}, "roller", "grasslandCare", "roller", true, true)
    combined("horsch/finer6SL/finer6SL", {6.25, 3.2, 2, 0.55}, "cultivator", "cultivators", "cultivator", false, true)
    combined("vaderstad/topDown600/topDown600", {3, 9.2, 3.75, 1.8}, "cultivator", "cultivators", "cultivator", true, true)
    combined("einboeck/pneumaticstarPro1200/pneumaticstarPro1200", {3.25, 8.1, 3.7, 2.77}, "weeder", "weeders", "cultivator", true)
    WorkAreaType, g_storeManager = oldWorkAreaType, oldStoreManager
end

-- Front hopper dimensions and steering pivots in root coordinates.
do
    local oldTranslation, oldParent = getTranslation, getParent
    local function hopper(path, wheel, size, bearing, pivot, position)
        local v = {rootNode = 1, configFileName = "data/vehicles/" .. path .. ".xml",
            spec_fillUnit = {}, configurations = {wheel = wheel}, spec_AdvancedDamageSystemImplement = {},
            size = {width = size[1], length = size[2], height = size[3], lengthOffset = size[4]}}
        if pivot then
            v.i3dMappings = {[pivot] = {nodeId = 2}}
            getTranslation = function(node) assert(node == 2) return unpack(position) end
            getParent = function(node) assert(node == 2) return 1 end
        end
        ADS_ImplementState.initializeState(v)
        ADS_VehicleProfile.refreshCatalog(v)
        ADS_ImplementState.detectCapabilities(v)
        local spec = v.spec_AdvancedDamageSystemImplement
        spec.components = {}
        for _, component in ipairs(ADS_Components.getApplicableComponents(v)) do
            spec.components[component.id] = {}
        end
        local points = verify(v)
        assert(points.seedMeter and points.seedMeterDrive and points.seedFan)
        assert(not points.seedOpeners and not points.seedDistribution and not points.chain)
        assert((points.bearing ~= nil) == bearing and (points.pivot ~= nil) == (pivot ~= nil))
        if pivot then assert(points.pivot.node == 1) end
        if bearing then
            local marker = ADS_VehicleProfile.getCatalogValue(v, "servicePoints.implementBearingLubricationMarker")
            assert(points.bearing[1] == marker[1] and points.bearing[3] == marker[3])
        end
    end
    hopper("kuhn/tf1512/tf1512", 1, {2.65, 2.1, 2.1, -0.35}, true, "wheelArm01", {0.4, 1.1, -0.72})
    for i = 1, 3 do hopper("horsch/partner1600FT/partner1600FT", i, {2.6, 1.7, 2, -0.2}, i > 1) end
    hopper("sola/aura/aura", 1, {2.35, 1.75, 1.92, 0.03}, false)
    hopper("sola/aura/aura", 2, {2.35, 1.75, 1.92, 0.03}, true, "packerWheelSteeringBar", {0.43, 0.67, -0.10})
    getTranslation, getParent = oldTranslation, oldParent
end

-- A modded two-section drill with a separate cultivator and a seed hopper.
-- Only the seed fill unit and the far sowing edge may guide its markers.
WorkAreaType = {SOWINGMACHINE = 7}
local positions = {
    [2] = {-2, 0, 1}, [3] = {0, 0, 1}, [4] = {-2, 0, -1.6},
    [5] = {0, 0, 1}, [6] = {2.6, 0, 1}, [7] = {0, 0, -1.8},
    [8] = {8, 0, 1}, [9] = {0, 2.8, 1.4}
}
local reads = 0
localToLocal = function(node, root, x, y, z)
    reads = reads + 1
    assert(root == 1 and node ~= 8)
    return unpack(positions[node])
end
local mod = drill("mods/test/drill.xml", {meterDrive = "electric", delivery = "pneumatic", fanDrive = "hydraulic"})
mod.spec_workArea = {workAreas = {
    {functionName = "processCultivatorArea", start = 8, width = 3},
    {type = 7, start = 2, width = 3, height = 4},
    {functionName = "processSowingMachineArea", start = 5, width = 6, height = 7}
}}
mod.spec_sowingMachine = {fillUnitIndex = 2}
mod.getFillUnitExactFillRootNode = function(_, index) assert(index == 2) return 9 end
local spec = mod.spec_AdvancedDamageSystemImplement
spec.components.cultivatorTines = {}
spec.implementCapabilities.tillageProfile = "cultivator"
local points = verify(mod)
assert(points.seedOpeners[1] == 2.6 and points.seedOpeners[3] == -1.8)
assert(points.seedMeter[3] == 1.4 and points.implementWorkingTools ~= nil)
local baseline = reads
for i = 1, 100 do
    assert(S.getInspectionZoneOffset(mod, "seedMeter") == points.seedMeter)
    assert(S.getFindingOffset(mod, "seedOpeners") == points["finding seedOpeners"])
end
assert(reads == baseline, "cached points do not rescan geometry")
spec.components.seedMeter.installed = false
assert(S.getInspectionZoneOffset(mod, "seedMeter") == points.seedMeter, "empty slot stays available for installation")
mod.folded = true
assert(S.getInspectionZoneOffset(mod, "seedOpeners")[1] < 1.5)
mod.folded = false
positions[6][1] = 15
assert(S.getInspectionZoneOffset(mod, "seedOpeners")[1] <= 3, "wide bars stay inside the work radius")
S.resetGeometryCache(mod)
mod.spec_workArea, mod.spec_sowingMachine = nil, nil
local fallback = verify(mod)
assert(fallback.seedMeter[3] == 0 and fallback.seedOpeners[3] < 0)
ADS_ServicePointOverrides = {
    pointId = function(_, id) return id end,
    resolve = function(_, id, offset, defaultsOnly)
        if id == "seedMeter" and not defaultsOnly then return {-0.9, 0.9, 0.75} end
        return offset
    end
}
S.resetGeometryCache(mod)
assert(S.getInspectionZoneOffset(mod, "seedMeter", true)[3] == 0)
assert(S.getInspectionZoneOffset(mod, "seedMeter")[3] == 0.75)
assert(S.getFindingOffset(mod, "seedMeter")[1] == -0.9, "finding follows edited service zone")
