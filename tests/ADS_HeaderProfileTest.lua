-- Header construction, physical grease points, wear modes and service-only stress routing.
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
dofile("scripts/core/ADS_ServicePoints.lua")
if ADS_Headers == nil then dofile("scripts/core/ADS_Headers.lua") end
local C, F, S = ADS_Components, ADS_Factors, ADS_ImplementState

local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

-- The header and harvester share drive artwork. Other header mechanisms have their own icons.
local iconCount = 0
for id, definition in pairs(C.COMPONENTS_BY_ID) do
    if definition.assemblyId == "headerMechanisms" then
        local path = "images/icons/service/components/" .. (id == "headerDrive" and "harvestDrive" or id) .. ".dds"
        equal(definition.icon, path, id .. " workshop icon")
        equal(C.getComponentIconPath(id), path, id .. " parts shop icon")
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

-- ModHub may use the same filename for different generations or expose a model year in the shop.
do
    local function year(path, design, stripe)
        local _, spec = newHeader("", false, {
            configFileName = g_modsDirectory .. path,
            configurations = {design = design, design2 = stripe}
        })
        if spec.isYearKnown then return spec.year end
    end
    local airFlex = "FS25_AirFlex_Series/AF225.xml"
    equal(year(airFlex, 1), 2026, "AirFLEX newest option first")
    equal(year(airFlex, 8), 2019, "AirFLEX oldest option")
    equal(year("FS25_AirFlex_Series/AF260.xml", 2), 2025, "shared AirFLEX model years")
    equal(year("FS25_OtherPack/AF225.xml", 1), nil, "no basename-only match")
    equal(year("FS25_CaseIH_3020/terraFlex3020_20.xml", 2), 2021, "later TerraFlex generation")
    equal(year("FS25_CaseIH_4400F/4412F.xml", 1, 3), 2014, "stripe does not change model year")
    equal(year("FS25_CaseIH_4400F/4412F.xml", 3, 1), 2021, "both later 4412F options use 2021")
    equal(year("FS25_NewHollandTX32/tx32Header/tx32Header.xml"), nil, "original TX 32 uses Vehicle Years")
    equal(year("FS25_NewHollandTX32/tx32Header/tx32Header_4_5m.xml"), 1988, "4.5 m TX 32 has its own XML")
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
do
    local function mappedKind(category, mappings, override, path)
        local properties = {["vehicle.cutter#fruitTypeCategories"] = category, [xmlRoot .. "#kind"] = override}
        local _, data = newHeader(path or "test/mappedHeader", false, {
            i3dMappings = mappings, xmlFile = {getValue = function(_, key) return properties[key] end}
        })
        return data.implementCapabilities.header.kind
    end
    local main = {reel = {}, beltCenter = {}, beltMain = {}}
    local sides = {reelArmRot = {}, beltCenter = {}, beltSides = {}}
    equal(mappedKind("grainHeader", main), "draper", "HD45X and HD50F center and main belts")
    equal(mappedKind("grainHeader", sides), "draper", "RD35F center and side belts")
    equal(mappedKind("grainHeader", {reel = {}, beltCenter = {}}), "auger", "single belt is inconclusive")
    equal(mappedKind("grainHeader", {reel = {}, beltMain = {}, beltSides = {}}), "auger", "missing center belt")
    equal(mappedKind("grainHeader", {beltCenter = {}, beltSides = {}}), "auger", "missing reel")
    equal(mappedKind(nil, main), "auger", "generic reel lacks grain category")
    equal(mappedKind("maizeHeader", main), "corn", "corn header keeps its construction")
    equal(mappedKind("grainHeader", main, "auger"), "auger", "explicit XML overrides belt inference")
    equal(mappedKind("grainHeader", sides, nil, "claas/vario620/vario620"), "auger", "catalog overrides belt inference")
end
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
    adsSeparateHydraulicCircuit = true,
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
equal(F.get(header, "implementTransportSpeed"), 0, "harvesting is not transport")
equal(F.get(header, "implementTurnInSoil"), 0, "a cutter is not a tillage tool")
equal(F.get(header, "implementHardSurfaceDrag"), 0, "no inferred contact from crop activity")
spec.headerLastHarvestLoad = 1
update()
equal(C.isComponentActive(header, "headerKnife"), true, "full width uses the same base-wear mode")

g_currentMission.time = g_currentMission.time + 1000
update()
equal(C.isComponentActive(header, "headerKnife"), false, "old crop processing expires")
equal(F.get(header, "implementWorkOverspeed"), 0, "empty drive at road speed does not incur harvest overspeed")
assert(F.get(header, "implementTransportSpeed") > 0, "mounted header still carries the transport penalty")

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

-- A trailer can carry a header without becoming its native attacher. The
-- towing vehicle already owns the vibration sample for this simulation step.
do
    local cutter, data = newHeader("claas/convioFlex1380/convioFlex1380")
    local state = data.operatingState
    local mounted = {}
    local tractor = {spec_motorized = {}, spec_AdvancedDamageSystem = {factorFrame = {values = {vibration = 0.63}}}}
    local trailer = {
        spec_dynamicMountAttacher = {dynamicMountedObjects = mounted}, root = tractor, speed = 25,
        getRootVehicle = function(self) return self.root end,
        getLastSpeed = function(self, useAttacher) assert(useAttacher); return self.speed end
    }
    cutter.getDynamicMountObject = function(self) return self.carrier end
    cutter.on, cutter.carrier = true, trailer
    data.headerLastHarvestTime = g_currentMission.time
    local function sample()
        S.updateHitchContext(cutter)
        S.updateOperatingState(cutter)
        F.updateImplement(cutter, 250, false)
        return F.get(cutter, "implementVibration")
    end
    equal(sample(), 0, "a pending mount supplies no vibration")
    equal(state.operatingMode, "STATIC", "inside the trailer trigger is not yet transport")
    mounted[cutter] = cutter
    equal(sample(), 0.63, "read the towing tractor's existing vibration")
    equal(state.speedKmh, 25, "use carrier speed even with a sleeping header")
    equal(state.operatingMode, "TRANSPORT", "dynamic transport")
    equal(S.isSimulationInactive(cutter), false, "a moving trailer wakes the simulation")
    equal(data.hitchContext.isAttached, false, "transport keeps the working hitch empty")
    equal(data.hitchContext.rootVehicle, nil, "the tractor is not a hydraulic or AI carrier")
    equal(ADS_Headers.getCombine(cutter), nil, "carried cutter has no working combine")
    equal(C.isComponentActive(cutter, "implementFrame"), true, "travel loads the frame")
    for _, key in ipairs({"headerDrive", "headerKnife", "implementHydraulicHoses", "implementHydraulicCylinders"}) do
        equal(C.isComponentActive(cutter, key), false, "no working load on " .. key)
    end
    equal(F.get(cutter, "implementHardSurfaceDrag"), 0, "road transport does not drag the cutter")
    equal(F.get(cutter, "implementWorkOverspeed"), 0, "road speed is not cutting overspeed")
    equal(F.get(cutter, "implementTransportSpeed"), 0, "the trailer supports the header frame")
    tractor.spec_AdvancedDamageSystem.factorFrame.values.vibration = 0.21
    equal(sample(), 0.21, "use the latest chassis sample")
    trailer.speed = 0
    equal(sample(), 0, "a stationary trailer transmits no vibration")
    equal(S.isSimulationInactive(cutter), true, "mounted and parked")
    equal(C.isComponentActive(cutter, "implementFrame"), false, "no transport wear while parked")
    trailer.speed, trailer.root = 25, {spec_motorized = {}}
    equal(sample(), 0, "a tractor without ADS contributes no invented vibration")
    equal(state.headerTransportActive, true, "transport still applies at zero vibration")
    trailer.root = combine
    combine.spec_AdvancedDamageSystem.factorFrame = {values = {vibration = 0.82}}
    equal(sample(), 0.82, "a different tractor tows the same trailer")
    equal(ADS_Headers.getCombine(cutter), nil, "being towed by a combine is not harvesting")
    trailer.isDeleted = true
    equal(sample(), 0, "discard deleted trailer")
    trailer.isDeleted = nil
    equal(sample(), 0.82, "mounted again")
    cutter.carrier = nil
    equal(sample(), 0, "unmount invalidates a stale trailer entry")
    equal(state.operatingMode, "STATIC", "detached header returns to rest")
    cutter.carrier, cutter.attacher, cutter.speed = trailer, combine, 8
    combine.spec_combine.attachedCutters[cutter] = true
    data.headerLastHarvestTime, data.headerLastHarvestLoad = g_currentMission.time, 0.75
    equal(sample(), 0, "working hitch takes precedence over a stale mount")
    equal(state.headerDriveActive, true, "drive resumes on the combine")
    equal(state.headerHarvestLoad, 0.75, "native harvesting resumes")
    combine.spec_combine.attachedCutters[cutter] = nil
    combine.spec_AdvancedDamageSystem.factorFrame = nil
end

-- Resolve actual points: a consumable can be applicable even if the grease gun
-- and the combined inspection report cannot find a physical target for it.
do
    local points, key = ADS_ServicePoints, "implementBearingLubrication"
    local count = 0
    local lift = 0
    getTranslation = function(node) assert(node == 3); return 3, 1, 0 end
    getParent = function(node) assert(node == 3); return 2 end
    localToWorld = function(node, x, y, z) return x + 10, y + (node == 2 and lift or 0), z - 5 end
    for identity, entry in pairs(ADS_VehicleCatalog.vehicles) do
        local profile = entry.features and entry.features.header
        local path = profile and identity:match("^basegame:data/vehicles/(.+)%.xml$")
        if path ~= nil then
            local service = entry.features.servicePoints
            local pivot = service.implementBearingLubricationNode
            local mappings = pivot and {[pivot] = {nodeId = 3}} or {}
            local forage = profile.kind == "rotary" or profile.kind == "pickup"
                or profile.kind == "disc" or profile.kind == "poplar"
            local machine, state = newHeader(path, forage, {rootNode = 1, i3dMappings = mappings})
            -- Verify that each fitted service has both a visible point and an
            -- interaction position, including variants without their own tank.
            for _, id in ipairs({"implementJointLubrication", "implementChainLubrication", "gearOil",
                "hydraulicOil", "hydraulicOilFilter"}) do
                local point, approach
                if id == "hydraulicOilFilter" then
                    point, approach = points.getFilterInteractionOffset(machine, id)
                elseif id == "gearOil" or id == "hydraulicOil" then
                    point, approach = points.getDrainInteractionOffset(machine, id)
                else
                    point, approach = points.getLubricationPointOffset(machine, id)
                end
                local applicable = ADS_Consumables.isConsumableApplicable(machine, id)
                equal(point ~= nil, applicable, path .. " marker " .. id)
                equal(approach ~= nil, applicable, path .. " reach " .. id)
            end
            local marker, reach = points.getLubricationPointOffset(machine, key)
            equal(state.implementCapabilities.hasRotatingSoilBearings, false, path .. " no tillage bearings")
            equal(marker ~= nil, true, path .. " working parts can be greased")
            equal(reach, marker, path .. " gun and server agree")
            equal(points.getEditableOffset(machine, "grease/" .. key .. "/marker"), marker, path .. " editable")
            local x, y, z = points.getOffsetPosition(machine, marker)
            equal(points.isLubricationPointWithinReach(machine, key, x, y, z), true, path .. " near")
            equal(points.isLubricationPointWithinReach(machine, key, x + 5, y, z, 1), false, path .. " far")
            if pivot then
                equal(marker.node, 2, path .. " anchored to carrier, not spinning shaft")
                lift = 0.6
                local _, raised = points.getOffsetPosition(machine, points.getLubricationPointOffset(machine, key))
                equal(raised, y + lift, path .. " follows carrier after caching")
                lift = 0
            else
                local fixed = service.implementBearingLubricationMarker
                for i = 1, 3 do equal(marker[i], fixed[i], path .. " fixed bearing coordinate") end
            end
            machine.attacher = {spec_combine = {attachedCutters = {[machine] = machine}}}
            equal(ADS_Headers.getCombine(machine), machine.attacher, path .. " mounted")
            equal(points.getInspectionPointOffset(machine, key, true), marker, path .. " shared inspection")
            machine.attacher = nil
            equal(points.getInspectionPointOffset(machine, key, true), marker, path .. " detached inspection")
            state.isExcludedByPlayer = true
            equal(points.getLubricationPointOffset(machine, key), nil, path .. " excluded after caching")
            count = count + 1
        end
    end
    equal(count >= 48, true, "all stock headers including parent-file variants")

    local mod = newHeader("test/thirdPartyPickup", true, {
        rootNode = 1, size = {width = 3.2, height = 1.6, length = 2, widthOffset = 0.25},
        spec_workArea = {workAreas = {{functionName = "processPickupCutterArea"}}}
    })
    local fallback = points.getLubricationPointOffset(mod, key)
    equal(fallback[1] < -1 and fallback[1] >= -1.35, true, "unmapped pickup uses the outer frame")
    mod.i3dMappings = {adsGreaseToolBearings = {nodeId = 4}}
    points.resetGeometryCache(mod)
    equal(points.getLubricationPointOffset(mod, key).node, 4, "authored point takes precedence")
end

-- Exercise the same consumables -> factors -> component failure -> dealer
-- claim path as a working header. Only the warranty term is supplied here.
do
    local L, VP = ADS_Consumables, ADS_VehiclePerformance
    local function near(actual, expected, label)
        equal(math.abs(actual - expected) < 1e-9, true, label .. " (" .. actual .. " vs " .. expected .. ")")
    end
    local function rig(path)
        local tool, data = newHeader(path or "macDon/fd250/fd250")
        local supply = {harvestState = {}, hydraulicLubricationLevel = 1, components = {hydraulicHoses = {}},
            consumables = {hydraulicOil = {level = 1, quality = 1}, transmissionHydraulicOil = {level = 1, quality = 1}}}
        tool.attacher = {spec_motorized = {}, spec_combine = {attachedCutters = {[tool] = true}},
            spec_AdvancedDamageSystem = supply, adsSeparateHydraulicCircuit = true,
            getIsMotorStarted = function() return true end}
        tool.on, tool.speed = true, tool.speedLimit
        tool.addBreakdown, tool.hasBreakdown = VP.addBreakdown, VP.hasBreakdown
        tool.getActiveBreakdowns = VP.getActiveBreakdowns
        L.initializeImplementState(tool)
        C.initializeState(tool)
        C.initializeFromOperatingHours(tool, 0)
        local function step(dt, inactive)
            g_currentMission.time = g_currentMission.time + dt
            data.headerLastHarvestTime, data.headerLastHarvestLoad = g_currentMission.time, 0.8
            data.lastHydraulicMotionTime = g_currentMission.time
            S.updateHitchContext(tool)
            S.updateOperatingState(tool)
            F.updateImplement(tool, dt, inactive)
            C.update(tool, dt, {inactive = inactive})
        end
        return tool, data.consumables, data.components, supply, step
    end

    local tool, fluids, parts, supply, step = rig("claas/vario620/vario620")
    local knife = parts.headerKnife
    fluids.implementBearingLubrication.level = 0.10
    step(10000, true)
    near(knife.maintenanceStress, 0, "parked header")
    for i = 1, 400 do
        step(10000)
        if knife.failureTotalStress ~= nil then break end
    end
    equal(knife.failureTotalStress > 0.1, true, "dry support reaches first knife failure")
    near(knife.failureMaintenanceStress, knife.stressHistory.implementBearingGreaseDeficit, "dry support evidence")
    local record = {factory = {expiresAt = 300, opHoursLimit = 100}}
    equal(ADS_Warranty.getActiveCoverage(tool, "headerKnife", record), nil, "dealer denies this knife claim")
    local frozen = knife.failureMaintenanceStress
    fluids.implementBearingLubrication.level = 1
    step(10000)
    near(knife.failureMaintenanceStress, frozen, "greasing after failure cannot change the claim")
    knife.failureDefect = true
    equal(ADS_Warranty.getActiveCoverage(tool, "headerKnife", record), record.factory, "factory defect stays covered")
    knife.failureDefect, knife.failureTotalStress = false, 0.4
    knife.failureMaintenanceStress = 0.09999
    equal(ADS_Warranty.getActiveCoverage(tool, "headerKnife", record), record.factory, "below warranty threshold")
    knife.failureMaintenanceStress = 0.1
    equal(ADS_Warranty.getActiveCoverage(tool, "headerKnife", record), nil, "both thresholds reached")
    knife.failureTotalStress = 0.4001
    equal(ADS_Warranty.getActiveCoverage(tool, "headerKnife", record), record.factory, "below minimum share")

    tool, fluids, parts, supply, step = rig("johnDeere/headerC16F/headerC16F")
    fluids.implementChainLubrication.level = 0.1
    step(1000)
    near(parts.headerFeed.maintenanceStress, 0, "unused chain slot is not evidence")
    tool, fluids, parts, supply, step = rig("geringhoff/northStar1230FB/northStar1230FB")
    fluids.implementChainLubrication.level = 0.1
    step(1000)
    equal(parts.headerDrive.maintenanceStress > 0, true, "drive chains implicate the drive")
    near(parts.headerFeed.maintenanceStress, 0, "drive chains do not implicate feed")
    local oldDriveStress = parts.headerDrive.maintenanceStress
    ADS_Headers.getProfile(tool).chainDrive = false
    step(1000)
    equal(parts.headerFeed.maintenanceStress > 0, true, "gathering chains implicate feed")
    near(parts.headerDrive.maintenanceStress, oldDriveStress, "gathering chains do not implicate the drive")

    tool, fluids, parts, supply, step = rig()
    fluids.implementBearingLubrication.level = 0.40
    supply.harvestState.groundWetness = 1
    step(1000)
    equal(parts.headerKnife.totalStress > 0, true, "wet crop still generates stress")
    near(parts.headerKnife.maintenanceStress, 0, "wet crop and exact tolerated grease threshold")
    fluids.implementBearingLubrication.level = 0.3999
    local baseline = parts.headerKnife.stressHistory.implementBearingGreaseDeficit
    step(1000)
    near(parts.headerKnife.maintenanceStress, parts.headerKnife.stressHistory.implementBearingGreaseDeficit - baseline,
        "only below-threshold grease contribution counts")

    tool, fluids, parts, supply, step = rig()
    fluids.hydraulicOil.quality = 0.35
    supply.hydraulicLubricationLevel = 0
    step(1000)
    near(parts.headerDrive.maintenanceStress, parts.headerDrive.totalStress * 0.5,
        "a smaller own-oil contribution cannot claim the full combined deficit")
    near(parts.implementHydraulicCylinders.maintenanceStress, 0, "own oil cannot incriminate combine-fed cylinders")
    supply.consumables.hydraulicOil.quality = 0
    local before, total = parts.headerDrive.maintenanceStress, parts.headerDrive.totalStress
    step(1000)
    near(parts.headerDrive.maintenanceStress - before, parts.headerDrive.totalStress - total,
        "two deficient circuits count only the maximum once")
    equal(parts.implementHydraulicCylinders.maintenanceStress > 0, true, "supply oil affects moving cylinders")

    -- Give the unused oil the opposite condition so a wrong reading cannot
    -- pass just because both tanks were initialized with fresh oil.
    for _, separate in ipairs({false, true}) do
        tool, fluids, parts, supply, step = rig()
        tool.attacher.adsSeparateHydraulicCircuit = separate
        local function setOils(working, unused)
            local oils = supply.consumables
            oils.transmissionHydraulicOil.quality = separate and unused or working
            oils.hydraulicOil.quality = separate and working or unused
            supply.transmissionHydraulicLubricationLevel =
                L.calculateOilLubrication(tool.attacher, "transmissionHydraulicOil", oils.transmissionHydraulicOil)
            supply.hydraulicLubricationLevel = L.calculateOilLubrication(tool.attacher, "hydraulicOil", oils.hydraulicOil)
        end
        local key = separate and "HVLP" or "UTTO"
        setOils(1, 0.1)
        fluids.hydraulicOil.level = 0.1
        step(1000)
        near(F.get(tool, "headerDriveHydraulicLubricationDeficit"), 0, key .. " healthy drive")
        near(F.get(tool, "headerCylinderHydraulicLubricationDeficit"), 0, key .. " healthy cylinders")
        near(parts.headerDrive.totalStress, 0, key .. " unused oil contributes no stress")
        setOils(0.1, 1)
        step(1000)
        near(F.get(tool, "headerDriveHydraulicLubricationDeficit"), 0.8, key .. " drive deficit")
        near(F.get(tool, "headerCylinderHydraulicLubricationDeficit"), 0.8, key .. " cylinder deficit")
        for _, part in ipairs({parts.headerDrive, parts.implementHydraulicCylinders}) do
            equal(part.totalStress > 0, true, key .. " contributes physical stress")
            near(part.maintenanceStress, part.totalStress, key .. " contributes matching warranty evidence")
        end
        fluids.hydraulicOil.quality = 0.07
        step(1000)
        near(F.get(tool, "headerDriveHydraulicLubricationDeficit"), 0.9, key .. " stronger draper deficit wins")
        near(F.get(tool, "headerCylinderHydraulicLubricationDeficit"), 0.8, key .. " reel stays on carrier")
        setOils(1, 1)
        step(1000)
        near(F.get(tool, "headerDriveHydraulicLubricationDeficit"), 0.9, key .. " independent draper tank")
        near(F.get(tool, "headerCylinderHydraulicLubricationDeficit"), 0, key .. " reel recovers after service")
    end

    tool, fluids, parts, supply, step = rig()
    fluids.gearOil.quality = 0.1
    step(1000)
    near(parts.headerDrive.maintenanceStress, parts.headerDrive.stressHistory.gearOilLubricationDeficit,
        "neglected gearbox oil")
    tool:addBreakdown("HEADER_DRIVE_FAILURE", {breakdownProgress = 0.6})
    fluids.gearOil.quality, fluids.gearOil.level = 1, 0.1
    before = parts.headerDrive.maintenanceStress
    step(1000)
    near(parts.headerDrive.maintenanceStress, before, "gear leak adds no maintenance evidence")
    near(parts.headerDrive.failureMaintenanceStress, before, "pre-leak evidence frozen")

    tool, fluids, parts, supply, step = rig()
    supply.hydraulicLubricationLevel, supply.consumables.hydraulicOil.level = 0.1, 0.16
    tool:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", {breakdownProgress = 0.8})
    step(1000)
    equal(parts.headerDrive.maintenanceStress > 0, true, "draper leak cannot excuse low supply oil")
    tool:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", {breakdownProgress = 0.8})
    before = parts.headerDrive.maintenanceStress
    step(1000)
    near(parts.headerDrive.maintenanceStress, before, "supply-side leak explains low supply level")
    supply.consumables.hydraulicOil.quality = 0.25
    total = parts.headerDrive.totalStress
    step(1000)
    near(parts.headerDrive.maintenanceStress - before, (parts.headerDrive.totalStress - total) * 0.5 / 0.8,
        "leaking supply still counts its independent quality deficit")
end

print("Header profiles, simulation modes and factor checks: " .. checks)
