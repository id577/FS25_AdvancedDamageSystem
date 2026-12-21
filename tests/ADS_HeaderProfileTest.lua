-- Header construction, per-mechanism wear modes and service-only stress routing.
-- Run with python tests/run_tests.py ADS_HeaderProfileTest.lua
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory, g_currentModName = "", "FS25_AdvancedDamageSystem"
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {time = 1000}
AttacherJoints = {JOINTTYPE_CUTTER = 3, JOINTTYPE_CUTTERHARVESTER = 4}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ImplementState.lua")
if ADS_Headers == nil then dofile("scripts/core/ADS_Headers.lua") end
local C, F, S = ADS_Components, ADS_Factors, ADS_ImplementState

local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

-- The parts shop and resale rows resolve the filename directly from the component ID.
local iconCount = 0
for id, definition in pairs(C.COMPONENTS_BY_ID) do
    if definition.assemblyId == "headerMechanisms" then
        local path = "images/icons/service/components/" .. id .. ".dds"
        equal(definition.icon, path, id .. " workshop and parts shop icon")
        local file = assert(io.open(path, "rb"))
        equal(file:read(4), "DDS ", id .. " icon format")
        file:close()
        iconCount = iconCount + 1
    end
end
equal(iconCount > 0, true, "header icons checked")

local function newHeader(path, forage, extra)
    local header = {
        configFileName = "data/vehicles/" .. path .. ".xml",
        spec_AdvancedDamageSystemImplement = {},
        spec_cutter = {},
        spec_attachable = {inputAttacherJoints = {{jointType = forage and 4 or 3}}},
        isServer = true, speed = 0, speedLimit = 12,
        getName = function(self) return self.configFileName end,
        getBrand = function() return 1 end,
        getIsTurnedOn = function(self) return self.on == true end,
        getAttacherVehicle = function(self) return self.attacher end,
        getRootVehicle = function(self) return self.root or self.attacher or self end,
        getLastSpeed = function(self) return self.speed end,
        getIsADSImplementExcluded = function(self) return self.spec_AdvancedDamageSystemImplement.isExcludedByPlayer end
    }
    for key, value in pairs(extra or {}) do header[key] = value end
    S.initializeState(header)
    ADS_VehicleProfile.resolveImplementProfile(header)
    S.detectCapabilities(header)
    return header, header.spec_AdvancedDamageSystemImplement
end

for _, row in ipairs({
    {"claas/vario620/vario620", false, "auger", "headerKnife", 6},
    {"macDon/fd250/fd250", false, "draper", "headerKnife", 6},
    {"johnDeere/headerC16F/headerC16F", false, "corn", "headerCorn", 6},
    {"geringhoff/sunLite40/sunLite40", false, "sunflower", "headerKnife", 4},
    {"geringhoff/miloStar1630/miloStar1630", false, "sorghum", "headerDiscs", 4},
    {"claas/orbis900/orbis900", true, "rotary", "headerDiscs", 6},
    {"claas/pickUp300/pickUp300", true, "pickup", "headerPickup", 6},
    {"krone/xDisc620/xDisc620", true, "disc", "headerBar", 4},
    {"newHolland/fb130/fb130", true, "poplar", "headerSaws", 4}
}) do
    local header, spec = newHeader(row[1], row[2])
    local caps = spec.implementCapabilities
    equal(caps.header.kind, row[3], "catalog header construction")
    equal(caps.header.workComponentId, row[4], "catalog working component")
    local found = {}
    local definitions = C.getApplicableComponents(header)
    for _, component in ipairs(definitions) do found[component.id] = true end
    equal(#definitions, row[5], "only installed header mechanisms appear")
    for _, id in ipairs({"implementFrame", "headerDrive", "headerFeed", row[4]}) do
        equal(found[id], true, "header lists " .. id)
    end
end

local terra = newHeader("caseIH/terraFlex3020/terraFlex3020")
equal(ADS_Hydraulic.getDataValue(terra, "motorFlowLpm"), 18, "3020 TerraFlex draw is the reel only")
do
    local H = ADS_Hydraulic
    local carrier = {
        configFileName = "data/vehicles/caseIH/axialFlow150/axialFlow150.xml",
        spec_combine = {attachedCutters = {[terra] = true}},
        spec_motorized = {}
    }
    terra.attacher, terra.on = carrier, true
    local pump = {
        type = H.getDataValue(carrier, "pumpType"),
        maxFlow = H.getDataValue(carrier, "pumpFlowLpm"),
        relief = H.getDataValue(carrier, "reliefPressureBar"),
        ratedRpm = 2200
    }
    local function solve(deliveryLoss)
        local context = {vehicle = carrier, pump = pump, cache = {}, consumers = {},
            spec = {implements = {{name = "3020 TerraFlex"}}, implementObjects = {terra}}}
        H.collectConsumers(context)
        equal(#context.consumers, 1, "stock 7160 + 3020 demands a single reel motor")
        return H.solve(pump, context.consumers, {rpm = 2200, oilTemperature = 50, oilLevel = 1, oilQuality = 1,
            deliveryLoss = deliveryLoss})
    end
    local healthy = solve(0)
    equal(healthy.deliveredFlow, healthy.demandFlow, "factory pair serves full rated flow in a steady-state solve")
    local failed = solve(0.95)
    equal(failed.deliveredFlow < failed.demandFlow, true, "severe pump delivery loss still restricts flow")
end
local _, convio = newHeader("claas/convioFlex1080/convioFlex1080")
equal(convio.implementCapabilities.header.beltMonitor, true, "CONVIO has a confirmed stopped belt signal")
local _, pickup = newHeader("kemper/plus360/plus360_johnDeere", true)
equal(pickup.implementCapabilities.header.kind, "rotary", "inherited Kemper store identity")
local autoChains = newHeader("claas/pickUp300/pickUp300", true)
equal(autoChains.spec_AdvancedDamageSystemImplement.implementCapabilities.header.hasChains, false, "automatic chain lubrication")
local _, unknownPickup = newHeader("test/thirdPartyPickup", true, {
    spec_workArea = {workAreas = {{functionName = "processPickupCutterArea"}}}
})
equal(unknownPickup.implementCapabilities.header.kind, "pickup", "pickup fallback uses work area construction")
local _, unknownDraper = newHeader("test/thirdPartyDraper", false, {i3dMappings = {reelArm = {}, draperBelt = {}}})
equal(unknownDraper.implementCapabilities.header.kind, "draper", "draper fallback uses construction mappings")
local xmlRoot = ADS_VehicleProfile.HEADER_XML_KEY
local xml = {
    [xmlRoot .. "#kind"] = "sorghum", [xmlRoot .. "#rows"] = 12,
    [xmlRoot .. "#gearOilLiters"] = 4, [xmlRoot .. "#hasChains"] = true,
    [xmlRoot .. "#hasHydraulicCylinders"] = true, [xmlRoot .. "#hasHydraulicLines"] = false
}
local xmlHeader, xmlSpec = newHeader("test/thirdPartySpecial", false, {
    xmlFile = {getValue = function(_, key) return xml[key] end}
})
equal(xmlSpec.implementCapabilities.header.kind, "sorghum", "XML override can classify an unknown model")
equal(xmlSpec.implementCapabilities.header.rows, 12, "model XML defines row count")
equal(xmlSpec.implementCapabilities.header.gearOilLiters, 4, "model XML defines oil service fill")
equal(xmlSpec.implementCapabilities.hasHydraulicLines, false, "an explicit false survives the hardware heuristic")
equal(#C.getApplicableComponents(xmlHeader), 5, "a cylinder-only declaration does not install a hose component")
local outside = newHeader("ropa/rrXL9/rrXL9")
equal(S.isSupportedImplement(outside), false, "specialty beet cutter outside scope")
local outsideMod = newHeader("test/thirdPartyBeet", false, {spec_cutter = {fruitTypeIndices = {8}}})
equal(S.isSupportedImplement(outsideMod), false, "an unsupported cutter remains unclassified")

local header, spec = newHeader("macDon/fd250/fd250")
local headerProfile = spec.implementCapabilities.header
equal(headerProfile.hydraulicOilLiters, 95, "FD250 has the separate 95 l reservoir")
equal(headerProfile.hasOwnHydraulicDrive, true, "belt pump uses local oil")
equal(headerProfile.hasHydraulicDrive, true, "reel motor uses combine oil")
equal(headerProfile.hydraulicCylindersUseOwnCircuit, false, "FD250 reel cylinders use combine oil")
equal(headerProfile.hydraulicLinesUseOwnCircuit, true, "FD250 line fault belongs to the draper tank")
local combine = {
    spec_motorized = {}, spec_combine = {attachedCutters = {[header] = true}},
    spec_AdvancedDamageSystem = {harvestState = {groundWetness = 0.75}, hydraulicLubricationLevel = 1},
    getIsMotorStarted = function() return true end
}
header.attacher = combine
header.on = true
local function update()
    S.updateHitchContext(header)
    S.updateOperatingState(header)
    F.updateImplement(header, 250, false)
end
update()
equal(S.isStandaloneServiceImplement(header), false, "mounted header shares the service menu")
equal(C.isComponentActive(header, "headerKnife"), false, "running unloaded is not active cutting")
equal(C.isComponentIdle(header, "headerKnife"), true, "turning alone accrues idle wear")
equal(C.isComponentIdle(header, "headerDrive"), true, "drive has an unloaded wear mode")
equal(C.getComponentDefinition("headerDrive").idleWear, 0.4, "drive idle wear share")
equal(C.isComponentActive(header, "implementHydraulicHoses"), true, "draper drive pressurizes its lines when running")
equal(C.isComponentActive(header, "implementHydraulicCylinders"), false, "a spinning reel does not move its cylinders")

spec.headerLastHarvestTime, spec.headerLastHarvestLoad = g_currentMission.time, 0
update()
equal(C.isComponentActive(header, "headerKnife"), true, "a successful cut can precede the current load sample")
spec.headerLastHarvestLoad = 0.25
header.speed = 18
update()
equal(C.isComponentActive(header, "headerKnife"), true, "partial width activates full base-wear mode")
equal(F.get(header, "wetCrop"), 0.1875, "grain head uses combine wetness and actual crop load")
equal(F.get(header, "implementWorkOverspeed"), 1, "full overspeed intensity at 150 percent")
equal(F.get(header, "implementTurnInSoil"), 0, "a cutter is not a tillage tool")
equal(F.get(header, "implementHardSurfaceDrag"), 0, "no inferred contact from crop activity")
spec.headerLastHarvestLoad = 1
update()
equal(C.isComponentActive(header, "headerKnife"), true, "full width uses the same base-wear mode")

g_currentMission.time = g_currentMission.time + 1000
update()
equal(C.isComponentActive(header, "headerKnife"), false, "old crop processing expires")
equal(F.get(header, "implementWorkOverspeed"), 0, "empty drive at road speed does not incur harvest overspeed")

ADS_Consumables.initializeImplementState(header)
local oils = spec.consumables
oils.hydraulicOil.quality, oils.hydraulicOil.level = 0, 1
oils.gearOil.quality, oils.gearOil.level = 0, 0
spec.lastHydraulicMotionTime = g_currentMission.time
update()
equal(F.get(header, "headerDriveHydraulicLubricationDeficit"), 1, "own degraded oil affects the draper motors")
equal(F.get(header, "headerCylinderHydraulicLubricationDeficit"), 0, "own oil cannot affect combine-fed cylinders")
equal(F.get(header, "gearOilLubricationDeficit") > 0, true, "unloaded gearboxes still need lubrication")

oils.hydraulicOil.quality, oils.hydraulicOil.level = 1, 0.1
update()
equal(F.get(header, "headerDriveHydraulicLubricationDeficit"), 0, "own hydraulic wear uses quality only")
combine.spec_AdvancedDamageSystem.hydraulicLubricationLevel = 0
update()
equal(F.get(header, "headerDriveHydraulicLubricationDeficit"), 1, "degraded combine-fed reel oil affects the drive")
equal(F.get(header, "headerCylinderHydraulicLubricationDeficit"), 1, "degraded combine-fed cylinder oil affects moving cylinders")
g_currentMission.time = g_currentMission.time + 1000
update()
equal(F.get(header, "headerCylinderHydraulicLubricationDeficit"), 0, "stationary cylinders accrue no hydraulic-oil deficit")

headerProfile.hasChains, headerProfile.chainDrive = true, true
ADS_Consumables.normalizeImplementState(header)
local chain = ADS_Consumables.getConsumableState(header, "implementChainLubrication")
chain.level = 0.25
C.initializeState(header)
C.initializeFromOperatingHours(header, 0)
update()
C.update(header, 1000)
equal(F.get(header, "implementChainGreaseDeficit"), 0.25, "header chains use the quadratic deficit")
equal(spec.components.headerDrive.stressHistory.implementChainGreaseDeficit > 0, true, "drive chains stress the drive")
equal(spec.components.headerFeed.stressHistory.implementChainGreaseDeficit, nil, "drive chains do not stress feeding")
headerProfile.chainDrive = false
update()
C.update(header, 1000)
equal(spec.components.headerFeed.stressHistory.implementChainGreaseDeficit > 0, true, "crop-gathering chains stress feeding")

-- Being pulled by the same combine through another attachment is transport only.
header.attacher, header.root = {}, combine
spec.headerLastHarvestTime = g_currentMission.time
update()
equal(S.isStandaloneServiceImplement(header), true, "trailer-carried header remains independently serviceable")
equal(spec.operatingState.headerDriveActive, false, "a non-working coupling has no drive even if a native bit stays on")
equal(C.isComponentActive(header, "implementFrame"), true, "frame works under transport load")
equal(C.isComponentActive(header, "implementHydraulicHoses"), false, "transport does not press rotary oil lines")

print("Header profiles, simulation modes and factor checks: " .. checks)
