-- Consumable help follows the hovered field, current row and vehicle capabilities.
dofile("scripts/ADS_Units.lua")
-- Run: python tests/run_tests.py ADS_InspectionFluidTooltipTest.lua
local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end

-- Exercise the saved XML contract before constructing the GUI doubles below.
-- A complete mock must not conceal missing elements in the actual dialog.
local xmlFile = assert(io.open("gui/dialogs/ADS_InspectionDialog.xml", "r"))
local xml = xmlFile:read("*a")
xmlFile:close()
local sourceFile = assert(io.open("gui/elements/ADS_ConsumableTooltip.lua", "r"))
local source = sourceFile:read("*a")
sourceFile:close()
local xmlIds = {}
for id in xml:gmatch('id="([^"]+)"') do
    check(xmlIds[id] == nil, "GUI id must be unique: " .. id)
    xmlIds[id] = true
end
for id in source:gmatch("self%.(fluidConditionTooltip[%w_]+):") do
    check(xmlIds[id], "saved XML must provide the tooltip element used by Lua: " .. id)
end
local lineCount = assert(tonumber(source:match("local FLUID_TOOLTIP_LINE_COUNT = (%d+)")))
for index = 1, lineCount do
    check(xmlIds["fluidConditionTooltipLine" .. index], "saved XML must provide every tooltip line")
end
local inlineCount = assert(tonumber(source:match("local FLUID_TOOLTIP_INLINE_COUNT = (%d+)")))
-- Inline fragments are cloned from the saved line template on first use.
for index = 1, 6 do
    check(xmlIds["fluidConditionTooltipStatus" .. index], "saved XML must provide every colored status")
end
for _, name in ipairs({"inspectionHoursAction",
    "inspectionLevelContainer", "inspectionDrainAction", "inspectionDrainIcon", "inspectionRemoveAction", "inspectionRemoveIcon"}) do
    check(xml:find('name="' .. name .. '"', 1, true), "saved XML must provide the reading hover target: " .. name)
end
check(not xml:find('name="inspectionConditionHelp"', 1, true), "obsolete question mark must not remain in fluid rows")

Class = function(class) return {__index = class} end
MessageDialog = {}
ADS_VehicleHubDialog = {closeWithMachine = function() return false end}
g_currentModDirectory = ""
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
getNormalizedScreenValues = function(x, y) return x / 1920, y / 1080 end
GuiUtils = {
    getNormalizedScreenValues = function(value)
        local x, y = value:match("([%d.]+)px ([%d.]+)px")
        return {tonumber(x) / 1920, tonumber(y) / 1080}
    end,
    checkOverlayOverlap = function(x, y, left, bottom, width, height)
        return x >= left and x <= left + width and y >= bottom and y <= bottom + height
    end
}
g_i18n = {getText = function(_, key)
    local sectionNames = {purpose = "Purpose", life = "Service life", activity = "Wear conditions",
        passive = "Passive wear", factors = "What accelerates wear", wear = "Effects of wear",
        failure = "When faulty", service = "Maintenance"}
    local section = key:match("^ads_ws_tip_component_section_(.+)$")
    if section ~= nil then return assert(sectionNames[section]) end
    local workshopStatuses = {
        ads_ws_component_status_normal = "No action required", ads_ws_component_status_attention = "Monitor",
        ads_state_fluid_overall_top_up_required = "Top-up required",
        ads_ws_component_status_replacement = "Replacement required", ads_spec_state_unknown = "Unknown",
        ads_ws_component_status_dismantled = "Dismantled"
    }
    workshopStatuses.ads_ws_component_status_no_visible_defects = "No visible defects"
    workshopStatuses.ads_ws_component_status_preventive_repair = "Preventive repair"
    workshopStatuses.ads_ws_component_status_fault = "Fault detected"
    workshopStatuses.ads_ws_component_status_defect = "Defective part"
    workshopStatuses.ads_ws_component_status_not_inspected = "Not inspected"
    if key == "ads_state_lubrication_level_required" then return "Lubrication required" end
    if key == "ads_ws_tip_component_radiator_life" or key == "ads_ws_tip_component_coolantPump_life"
        or key == "ads_ws_tip_component_thermostat_life" or key == "ads_ws_tip_component_coolingFanDrive_life"
        or key == "ads_ws_tip_component_alternator_life" or key == "ads_ws_tip_component_engineControlUnit_life"
        or key == "ads_ws_tip_component_engineWiringHarness_life" or key == "ads_ws_tip_component_dryClutchPack_life"
        or key == "ads_ws_tip_component_powershiftClutchPack_life" or key == "ads_ws_tip_component_torqueConverter_life"
        or key == "ads_ws_tip_component_cvtVariator_life" or key == "ads_ws_tip_component_manualGearSet_life"
        or key == "ads_ws_tip_component_powershiftGearSet_life" or key == "ads_ws_tip_component_automaticGearSet_life"
        or key == "ads_ws_tip_component_transmissionHydraulicControl_life" or key == "ads_ws_tip_component_differentialFinalDrive_life"
        or key == "ads_ws_tip_component_finalReductionSet_life" or key == "ads_ws_tip_component_ptoClutch_life"
        or key == "ads_ws_tip_component_ptoDriveShaft_life" or key == "ads_ws_tip_component_brakeMechanisms_life"
        or key == "ads_ws_tip_component_steeringMechanism_life" or key == "ads_ws_tip_component_frontDriveAxle_life"
        or key == "ads_ws_tip_component_trackTensioner_life" or key == "ads_ws_tip_component_harvestDrive_life"
        or key == "ads_ws_tip_component_threshingSeparationUnit_life" or key == "ads_ws_tip_component_unloadingAuger_life"
        or key == "ads_ws_tip_component_forageChoppingUnit_life" or key == "ads_ws_tip_component_forageDischargeUnit_life"
        or key == "ads_ws_tip_component_rootCropCleaningUnit_life" or key == "ads_ws_tip_component_vegetableHarvestingUnit_life"
        or key == "ads_ws_tip_component_sugarcaneChoppingUnit_life" or key == "ads_ws_tip_component_vineShakingUnit_life"
        or key == "ads_ws_tip_component_cottonPickingUnit_life" or key == "ads_ws_tip_component_hopperUnloadingMechanism_life"
        or key == "ads_ws_tip_component_unloadingConveyor_life" or key == "ads_ws_tip_component_cottonModuleHandlingUnit_life"
        or key == "ads_ws_tip_component_cylinderPistonCranktrain_life" or key == "ads_ws_tip_component_cylinderHeadValveTrain_life"
        or key == "ads_ws_tip_component_turbocharger_life" or key == "ads_ws_tip_component_engineOilPump_life"
        or key == "ads_ws_tip_component_highPressureFuelPump_life" or key == "ads_ws_tip_component_injectorSet_life"
        or key == "ads_ws_tip_component_plowShares_life" or key == "ads_ws_tip_component_subsoilerShanks_life"
        or key == "ads_ws_tip_component_cultivatorTines_life" or key == "ads_ws_tip_component_harrowDiscs_life"
        or key == "ads_ws_tip_component_rollerDrums_life" or key == "ads_ws_tip_component_implementToolBearings_life"
        or key == "ads_ws_tip_component_implementHydraulicCylinders_life" or key == "ads_ws_tip_component_implementHydraulicHoses_life"
        or key == "ads_ws_tip_component_implementFrame_life" or key == "ads_ws_tip_component_implementRunningGear_life"
        or key:match("^ads_ws_tip_component_header%u%a+_life$") then
        return key .. " [b]%s active hours[/b]"
    end
    if key == "ads_ws_tip_component_starterMotor_life" then return key .. " [b]%s attempts[/b]" end
    if workshopStatuses[key] ~= nil then return workshopStatuses[key] end
    if key ~= "ads_inspection_tip_implementChainLubrication_info"
        and key:match("^ads_inspection_tip_%a+Lubrication_info$") then
        return key .. " [g=PREMIUM]Bearing grease[/g], [g=ORIGINAL]heavy-duty MoS2 grease[/g] and [g=LIZARD]universal grease[/g]."
    end
    if key == "ads_inspection_tip_cleanfix_install" then return key .. " %s / %s / %s" end
    local levelColors = {ads_inspection_tip_level_green = "Green", ads_inspection_tip_level_yellow = "Yellow",
        ads_inspection_tip_level_red = "Red"}
    if levelColors[key] ~= nil then return levelColors[key] .. " — " .. key end
    if key == "ads_inspection_tip_service_motorOil" or key == "ads_inspection_tip_service_transmissionHydraulicOil" then
        return key .. " [b]%s operating hours[/b] / [b]%s operating hours[/b]"
    elseif key == "ads_inspection_tip_service_coolant" or key == "ads_inspection_tip_service_fluid_only" then
        return key .. " [b]%s operating hours[/b]"
    elseif key == "ads_inspection_tip_service_airFilter" or key == "ads_inspection_tip_service_oilFilter"
        or key == "ads_inspection_tip_service_internalFilter" then
        return key .. " [b]%s operating hours[/b]"
    end
    if key:match("^ads_inspection_tip_.*_tiers$") and not key:find("_intro_", 1, true)
        and not key:find("_title_", 1, true) then
        return "Lizard — " .. key .. "_lizard\nOriginal — " .. key .. "_original\nPremium — " .. key .. "_premium"
    end
    return key
end}
local showCursor = true
g_inputBinding = {getShowMouseCursor = function() return showCursor end}
g_gui = {}
local tierColors = {LIZARD = {0.08, 0.20, 0.05, 1}, ORIGINAL = {0.07, 0.16, 0.34, 1}, PREMIUM = {0.20, 0.11, 0.37, 1}}
local componentTierColors = {USED = {0.13, 0.13, 0.15, 1}, AFTERMARKET = tierColors.LIZARD,
    OEM = tierColors.ORIGINAL, PREMIUM = tierColors.PREMIUM}
local displayScale = 1
local replacementIntervals = {motorOil = 5, oilFilter = 5, transmissionHydraulicOil = 20,
    transmissionHydraulicOilFilter = 10, coolant = 20, airFilter = 5, fuelFilter = 10}
ADS_Maintenance = {getRecommendedConsumableReplacementIntervalHours = function(key) return replacementIntervals[key] end}
ADS_Utils = {
    COLOR_ORANGE = {0.85, 0.5, 0.15, 1},
    getServiceIntervalDisplayScale = function() return displayScale end,
    applyNameBadges = function() end,
    centerBadges = function() end,
    getTierBadge = function(kind, tier)
        if kind == "component" then
            return componentTierColors[tier] ~= nil and {color = componentTierColors[tier],
                text = g_i18n:getText("ads_spec_part_types_" .. tier:lower())} or nil
        end
        return tierColors[tier] ~= nil and {color = tierColors[tier]} or nil
    end
}
ADS_Consumables = {
    getFluidMaterialKey = function(_, key) return key end,
    getConsumableNameKey = function(vehicle, key, defaultKey)
        if vehicle.hydraulics == false then
            return key == "transmissionHydraulicOilFilter" and "ads_ws_consumable_transmission_filter"
                or "ads_inspection_transmission_fluid"
        end
        return defaultKey
    end
}
dofile("scripts/ADS_Config.lua")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
ADS_Components = {
    APPLICABILITY = {CVT_TRANSMISSION = "cvtTransmission", FINITE_HARVEST_HOPPER = "finiteHarvestHopper",
        DIRECT_HARVEST_CONVEYOR = "directHarvestConveyor"},
    isApplicable = function(vehicle, rule)
        return rule == "cvtTransmission" and vehicle.testCvt == true
            or rule == "finiteHarvestHopper" and vehicle.testFiniteHopper == true
            or rule == "directHarvestConveyor" and vehicle.testDirectConveyor == true
    end,
    getComponentNominalLifeHours = function(id)
        local factor = id == "radiator" and 1 or id == "coolantPump" and 0.85
            or (id == "thermostat" or id == "coolingFanDrive" or id == "alternator" or id == "engineWiringHarness") and 0.9
            or id == "engineControlUnit" and ADS_Config.COMPONENTS.ECU_NOMINAL_LIFE
            or id == "dryClutchPack" and 0.7 or id == "powershiftClutchPack" and 0.95
            or id == "torqueConverter" and 1.05 or id == "cvtVariator" and 0.9
            or (id == "manualGearSet" or id == "differentialFinalDrive") and 1.15
            or (id == "powershiftGearSet" or id == "transmissionHydraulicControl") and 1
            or id == "automaticGearSet" and 1.05 or id == "finalReductionSet" and 0.95
            or (id == "ptoClutch" or id == "ptoDriveShaft") and 0.75 or id == "brakeMechanisms" and 0.65
            or id == "steeringMechanism" and 0.85 or id == "frontDriveAxle" and 0.95
            or id == "trackTensioner" and ADS_Config.COMPONENTS.TRACK_TENSIONER.NOMINAL_LIFE
            or id == "harvestDrive" and ADS_Config.COMPONENTS.HARVEST.DRIVE.NOMINAL_LIFE
            or id == "threshingSeparationUnit" and ADS_Config.COMPONENTS.HARVEST.THRESHING.NOMINAL_LIFE
            or id == "unloadingAuger" and ADS_Config.COMPONENTS.HARVEST.UNLOADING.NOMINAL_LIFE
            or id == "forageChoppingUnit" and ADS_Config.COMPONENTS.HARVEST.FORAGE_CHOPPING.NOMINAL_LIFE
            or id == "forageDischargeUnit" and ADS_Config.COMPONENTS.HARVEST.FORAGE_DISCHARGE.NOMINAL_LIFE
            or id == "rootCropCleaningUnit" and ADS_Config.COMPONENTS.HARVEST.ROOT_CROP.NOMINAL_LIFE
            or id == "vegetableHarvestingUnit" and ADS_Config.COMPONENTS.HARVEST.VEGETABLE.NOMINAL_LIFE
            or id == "sugarcaneChoppingUnit" and ADS_Config.COMPONENTS.HARVEST.SUGARCANE.NOMINAL_LIFE
            or id == "vineShakingUnit" and ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING.NOMINAL_LIFE
            or id == "cottonPickingUnit" and ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING.NOMINAL_LIFE
            or id == "hopperUnloadingMechanism" and ADS_Config.COMPONENTS.HARVEST.HOPPER_TIPPER.NOMINAL_LIFE
            or id == "unloadingConveyor" and ADS_Config.COMPONENTS.HARVEST.CONVEYOR.NOMINAL_LIFE
            or id == "cottonModuleHandlingUnit" and ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.NOMINAL_LIFE
            or id == "cylinderPistonCranktrain" and 1.2 or id == "cylinderHeadValveTrain" and 1.15
            or id == "turbocharger" and 0.9 or id == "engineOilPump" and 1.05
            or id == "highPressureFuelPump" and 0.95 or id == "injectorSet" and 0.85
            or id == "plowShares" and 0.30 or id == "subsoilerShanks" and 0.40
            or id == "cultivatorTines" and 0.35 or id == "harrowDiscs" and 0.50
            or id == "rollerDrums" and 0.80 or id == "implementToolBearings" and 0.65
            or id == "implementHydraulicCylinders" and 0.60 or id == "implementHydraulicHoses" and 0.55
            or id == "implementFrame" and ADS_Config.COMPONENTS.IMPLEMENT_FRAME.NOMINAL_LIFE
            or id == "implementRunningGear" and 1.30
            or id:match("^header%u") and ADS_Config.COMPONENTS.HEADER[id:sub(7):upper() .. "_LIFE"] or nil
        return factor ~= nil and factor * ADS_Config.COMPONENTS.VEHICLE_LIFESPAN or nil
    end,
    getComponentNominalLifeCycles = function(id)
        if id ~= "starterMotor" then return nil end
        local config = ADS_Config.COMPONENTS
        return config.STARTER_CYCLES_AT_DEFAULT_LIFESPAN * config.STARTER_NOMINAL_LIFE
            * config.VEHICLE_LIFESPAN / config.DEFAULT_VEHICLE_LIFESPAN
    end,
    getComponentDefinition = function(id)
        local harvestConfig = id == "rootCropCleaningUnit" and ADS_Config.COMPONENTS.HARVEST.ROOT_CROP
            or id == "vegetableHarvestingUnit" and ADS_Config.COMPONENTS.HARVEST.VEGETABLE
            or id == "sugarcaneChoppingUnit" and ADS_Config.COMPONENTS.HARVEST.SUGARCANE
            or id == "vineShakingUnit" and ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING
            or id == "cottonPickingUnit" and ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING or nil
        if harvestConfig ~= nil then
            return {passiveWear = harvestConfig.PASSIVE_WEAR, wearEffects = {{
                id = "YIELD_REDUCTION_MODIFIER", applicability = "finiteHarvestHopper"
            }}}
        end
        return (id == "cylinderHeadValveTrain" or id == "injectorSet") and {passiveWear = 0.01}
            or id == "turbocharger" and {passiveWear = 0.02}
            or (id == "cylinderPistonCranktrain" or id == "engineOilPump" or id == "highPressureFuelPump") and {passiveWear = 0}
            or id == "radiator" and {passiveWear = 0.05} or id == "coolantPump" and {passiveWear = 0.01}
            or id == "thermostat" and {passiveWear = 0} or id == "coolingFanDrive" and {passiveWear = 0.02}
            or id == "alternator" and {passiveWear = 0.04} or id == "starterMotor" and {passiveWear = 0.03}
            or id == "engineControlUnit" and {passiveWear = 0.01}
            or (id == "engineWiringHarness" or id == "dryClutchPack" or id == "brakeMechanisms") and {passiveWear = 0.05}
            or id == "differentialFinalDrive" and {passiveWear = 0.01} or id == "finalReductionSet" and {passiveWear = 0.02}
            or (id == "ptoDriveShaft" or id == "steeringMechanism") and {passiveWear = 0.04}
            or id == "frontDriveAxle" and {passiveWear = 0.03}
            or id == "trackTensioner" and {passiveWear = ADS_Config.COMPONENTS.TRACK_TENSIONER.PASSIVE_WEAR}
            or id == "harvestDrive" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.DRIVE.PASSIVE_WEAR}
            or id == "threshingSeparationUnit" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.THRESHING.PASSIVE_WEAR}
            or id == "unloadingAuger" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.UNLOADING.PASSIVE_WEAR}
            or id == "forageChoppingUnit" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.FORAGE_CHOPPING.PASSIVE_WEAR}
            or id == "forageDischargeUnit" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.FORAGE_DISCHARGE.PASSIVE_WEAR}
            or id == "hopperUnloadingMechanism" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.HOPPER_TIPPER.PASSIVE_WEAR}
            or id == "unloadingConveyor" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.PASSIVE_WEAR}
            or id == "cottonModuleHandlingUnit" and {passiveWear = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.PASSIVE_WEAR}
            or (id == "powershiftClutchPack" or id == "torqueConverter" or id == "cvtVariator" or id == "manualGearSet"
                or id == "powershiftGearSet" or id == "automaticGearSet" or id == "transmissionHydraulicControl" or id == "ptoClutch"
                or id == "implementRunningGear")
                and {passiveWear = 0}
            or (id == "plowShares" or id == "subsoilerShanks" or id == "cultivatorTines" or id == "harrowDiscs"
                or id == "rollerDrums" or id == "implementHydraulicCylinders") and {passiveWear = 0.03}
            or id == "implementToolBearings" and {passiveWear = 0.02}
            or id == "implementHydraulicHoses" and {passiveWear = 0.08}
            or id == "implementFrame" and {passiveWear = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.PASSIVE_WEAR}
            or id:match("^header%u") and {passiveWear = ADS_Config.COMPONENTS.HEADER.PASSIVE_WEAR} or nil
    end
}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")

local function element(x, width)
    return {
        visible = true, text = "", position = {x, 0.2}, size = {width, 22 / 1080},
        absPosition = {x, 0.2}, absSize = {width, 22 / 1080},
        getIsVisible = function(self) return self.visible end,
        setVisible = function(self, value) self.visible = value end,
        setText = function(self, value) self.text = value end,
        setTextColor = function(self, r, g, b, a) self.textColor = {r, g, b, a} end,
        setImageFilename = function(self, filename) self.imageFilename = filename end,
        setImageColor = function() end,
        getTextWidth = function(self) return #self.text * 6 * (self.textBold and 1.1 or 1) / 1920 end,
        clone = function(self, parent, includeId, suppressOnCreate)
            check(includeId == false and suppressOnCreate == true, "inline clones do not duplicate XML IDs or callbacks")
            local cloned = element(self.position[1], self.size[1])
            cloned.parent = parent
            parent.createdInlineElements = parent.createdInlineElements or {}
            table.insert(parent.createdInlineElements, cloned)
            return cloned
        end,
        setPosition = function(self, xPos, yPos)
            self.position = {xPos or self.position[1], yPos or self.position[2]}
        end,
        setAbsolutePosition = function(self, xPos, yPos) self.absPosition = {xPos, yPos} end,
        setSize = function(self, widthValue, heightValue)
            self.size = {widthValue or self.size[1], heightValue or self.size[2]}
            self.absSize = {widthValue or self.absSize[1], heightValue or self.absSize[2]}
        end
    }
end

local dialog = setmetatable({isDialogOpen = true, vehicle = {}}, {__index = ADS_InspectionDialog})
dialog.technicalFluidsList = element(0, 0.9)
dialog.filtersList = element(0, 0.9)
dialog.coolingAndAirList = element(0, 0.9)
dialog.lubricationList = element(0, 0.9)
dialog.findingsList = element(0, 0.9)
dialog.fluidConditionTooltipBox = element(0, 620 / 1920)
dialog.fluidConditionTooltipSurface = element(2 / 1920, 636 / 1920)
dialog.fluidConditionTooltipTitle = element(0, 564 / 1920)
dialog.fluidConditionTooltipTitle:setTextColor(0.21, 0.33, 0.04, 1)
dialog.fluidConditionTooltipDivider = element(0, 600 / 1920)
dialog.fluidConditionTooltipInfo = element(0, 24 / 1920)
for index = 1, 24 do dialog["fluidConditionTooltipLine" .. index] = element(0, 600 / 1920) end
for index = 1, 6 do dialog["fluidConditionTooltipStatus" .. index] = element(0, 600 / 1920) end
local fields = {
    inspectionIcon = element(0.01, 0.02), inspectionTitle = element(0.04, 0.10),
    tierBadge = element(0.15, 0.02), tierBadgeText = element(0.15, 0.02),
    inspectionCondition = element(0.20, 140 / 1920)
}
fields.inspectionHoursAction = element(0.35, 0.03)
fields.inspectionLevelContainer = element(0.40, 0.20)

fields.inspectionDrainAction = element(0.65, 0.08)
fields.findingIcon = element(0.01, 0.02)
fields.findingText = element(0.04, 0.66)
local cell = {getAttribute = function(_, name) return fields[name] end}
local hoveredCell = cell
dialog.technicalFluidsList.getElementAtScreenPosition = function() return hoveredCell end
dialog.filtersList.getElementAtScreenPosition = function() return hoveredCell end
dialog.coolingAndAirList.getElementAtScreenPosition = function() return hoveredCell end
dialog.lubricationList.getElementAtScreenPosition = function() return hoveredCell end
dialog.findingsList.getElementAtScreenPosition = function() return hoveredCell end
g_gui.currentListener = {target = dialog}

local greaseKeys = {workUnitLubrication = true, chassisLubrication = true, loaderLubrication = true, hitchLubrication = true, ptoLubrication = true, implementChainLubrication = true}
greaseKeys.harvestProcessingLubrication = true
local filterKeys = {airFilter = true, oilFilter = true, fuelFilter = true, transmissionHydraulicOilFilter = true}
local buildFindings
for index = 1, 50 do
    local name, value = debug.getupvalue(ADS_InspectionDialog.updateMotorizedRows, index)
    if name == nil then break end
    if name == "buildFindingsData" then buildFindings = value end
end
check(buildFindings ~= nil, "exercise the actual finding row builder")
local function bind(key, hydraulics, supported)
    dialog.vehicle.hydraulics = hydraulics
    local row = {consumableKey = key, title = key, supported = supported, showBar = true,
        conditionStatusKey = "ads_inspection_status_serviceable"}
    local isExternal = key == "radiator" or key == "airIntake"
    local isGrease = greaseKeys[key] == true
    local isFinding = key == "findingsNone" or key == "findingsSuspicious"
    if isFinding then row = buildFindings(key == "findingsSuspicious" and {"observed symptom"} or {})[1] end
    if isExternal then row.consumableKey, row.target = nil, key end
    local isPart = not isExternal and not isGrease and not isFinding and key ~= "motorOil" and key ~= "transmissionHydraulicOil" and key ~= "hydraulicOil" and key ~= "coolant"
    dialog.technicalFluidsList:setVisible(not isPart and not isExternal and not isGrease and not isFinding)
    dialog.filtersList:setVisible(isPart)
    dialog.coolingAndAirList:setVisible(isExternal)
    dialog.lubricationList:setVisible(isGrease)
    dialog.findingsList:setVisible(isFinding)
    local list = isFinding and dialog.findingsList or isGrease and dialog.lubricationList or isExternal and dialog.coolingAndAirList
        or isPart and dialog.filtersList or dialog.technicalFluidsList
    if isFinding then dialog.findingsData = {row}
    elseif isGrease then dialog.lubricationData = {row}
    elseif isExternal then dialog.coolingAndAirData = {row}
    elseif isPart then dialog.filtersData = {row} else dialog.technicalFluidsData = {row} end
    for _, name in ipairs({"tierBadge", "tierBadgeText",
        "inspectionHoursAction", "inspectionLevelContainer"}) do
        fields[name]:setVisible(not isExternal)
    end
    dialog.activeTooltipRow = row
    dialog:populateCellForItemInSection(list, 1, 1, cell)
    return row
end

local function popupText()
    local lines = {}
    for index = 1, dialog.fluidConditionTooltipLineCount or 24 do
        local line = dialog["fluidConditionTooltipLine" .. index]
        if line.visible then
            local prefix = ""
            for statusIndex = 1, 8 do
                local label = dialog["fluidConditionTooltipStatus" .. statusIndex]
                if label ~= nil and label.visible and label.position[2] == line.position[2] then
                    prefix = label.text
                    check(math.abs(label.position[1] + label.size[1] - line.position[1]) < 0.00001,
                        "colored status meets its white explanation without overlap")
                end
            end
            local fragments = {}
            for inlineIndex = 1, dialog.fluidConditionTooltipInlineCount or inlineCount do
                local fragment = dialog["fluidConditionTooltipInline" .. inlineIndex]
                if fragment.visible and fragment.position[2] == line.position[2] then
                    fragments[#fragments + 1] = fragment
                end
            end
            table.sort(fragments, function(left, right) return left.position[1] < right.position[1] end)
            local text = prefix .. line.text
            local rightEdge = line.position[1] + line.size[1]
            for _, fragment in ipairs(fragments) do
                check(math.abs(fragment.position[1] - rightEdge) < 0.00001, "inline font runs meet without overlap")
                text = text .. fragment.text
                rightEdge = fragment.position[1] + fragment.size[1]
            end
            table.insert(lines, text)
            local isWhite = line.textColor[1] == 1 and line.textColor[2] == 1 and line.textColor[3] == 1
            local isOrange = line.textColor[1] == ADS_Utils.COLOR_ORANGE[1]
                and line.textColor[2] == ADS_Utils.COLOR_ORANGE[2] and line.textColor[3] == ADS_Utils.COLOR_ORANGE[3]
            local isGreaseColor = false
            if greaseKeys[dialog.activeTooltipRow.consumableKey] then
                for _, color in pairs(tierColors) do
                    if line.textColor[1] == color[1] and line.textColor[2] == color[2] and line.textColor[3] == color[3] then
                        isGreaseColor = true
                    end
                end
            end
            local titleColor = dialog.fluidConditionTooltipTitle.textColor
            local isHeading = dialog.activeTooltipRow.componentId ~= nil
                and line.textColor[1] == titleColor[1] and line.textColor[2] == titleColor[2] and line.textColor[3] == titleColor[3]
            check(isWhite or isOrange or isGreaseColor or isHeading, "body uses only the intended text and heading colors")
        end
    end
    return table.concat(lines, " ")
end

local function checkComponentHeadings()
    local fragments = {}
    for _, group in ipairs({{"fluidConditionTooltipLine", dialog.fluidConditionTooltipLineCount or 24},
        {"fluidConditionTooltipInline", dialog.fluidConditionTooltipInlineCount or inlineCount}}) do
        for index = 1, group[2] do
            local field = dialog[group[1] .. index]
            if field ~= nil and field.visible then
                check(not field.text:find("[h]", 1, true) and not field.text:find("[/h]", 1, true),
                    "heading markup never reaches the GUI")
                fragments[#fragments + 1] = field
            end
        end
    end
    for _, section in ipairs({"purpose", "life", "activity", "passive", "factors", "wear", "failure", "service"}) do
        local expected = g_i18n:getText("ads_ws_tip_component_section_" .. section) .. ":"
        local heading
        for _, field in ipairs(fragments) do
            if field.text == expected then
                check(heading == nil, "each component section heading is drawn exactly once")
                heading = field
            end
        end
        check(heading ~= nil, "all component paragraphs have section headings")
        for channel = 1, 4 do
            check(heading.textColor[channel] == dialog.fluidConditionTooltipTitle.textColor[channel],
                "section heading matches the resolved popup title color")
        end
        if section == "purpose" then
            local sameLineBody = false
            for _, field in ipairs(fragments) do
                if field ~= heading and field.position[2] == heading.position[2]
                    and field.position[1] >= heading.position[1] + heading.size[1] - 0.00001 and field.text:match("[^ ]") then
                    sameLineBody = true
                end
            end
            check(sameLineBody, "a short heading shares its line with the description")
        end
    end
end

local function hover(name, expectedKind, allowWarning)
    local field = fields[name]
    g_lastMousePosX, g_lastMousePosY = field.absPosition[1] + 0.005, field.absPosition[2] + 0.01
    dialog:hideFluidConditionTooltip()
    dialog:updateFluidConditionTooltip(16)
    dialog:updateFluidConditionTooltip(499)
    check(not dialog.fluidConditionTooltipBox.visible, "hover delay must elapse")
    dialog:updateFluidConditionTooltip(1)
    check(dialog.fluidConditionTooltipBox.visible, "hover must open the tooltip")
    local popup = dialog.fluidConditionTooltipBox
    local title = dialog.fluidConditionTooltipTitle
    local divider = dialog.fluidConditionTooltipDivider
    local kind = expectedKind or (name == "findingIcon" or name == "findingText") and "findings"
        or (name == "partStatus" or name == "statusIcon") and "maintenanceStates"
        or name == "inspectionCondition" and "states"
        or (name == "tierBadge" or name == "tierBadgeText") and "tiers"
        or (name:find("Replacement") or name:find("Hours")) and "hours"
        or name:find("Level") and "level"
        or name == "inspectionDrainAction" and "drain" or "info"
    local row = dialog.activeTooltipRow
    local isExternal = row.target == "radiator" or row.target == "airIntake"
    local isGrease = greaseKeys[row.consumableKey] == true
    local isChainOil = row.consumableKey == "implementChainLubrication"
    local isPart = row.consumableKey ~= "motorOil" and row.consumableKey ~= "transmissionHydraulicOil" and row.consumableKey ~= "coolant"
    local titleKey = isChainOil and kind == "lubricate" and "ads_oiler_action"
        or isChainOil and (kind == "states" or kind == "tiers" or kind == "maintenanceGreaseLevel"
            or kind == "maintenanceStates") and "ads_filltype_chain_oil"
        or kind == "drain" and "ads_inspection_action_drain"
        or kind == "remove" and "ads_inspection_action_remove"
        or isGrease and kind == "states" and "ads_inspection_tip_title_grease_states"
        or kind == "maintenanceQuality" and "ads_ws_detail_quality"
        or kind == "maintenanceFilterCondition" and "ads_ws_tip_title_filter_states"
        or kind == "maintenanceGreaseLevel" and "ads_ws_tip_title_grease_level"
        or kind == "maintenanceBatteryCondition" and "ads_ws_tip_title_battery_states"
        or kind == "maintenanceBatteryCharge" and "ads_ws_tip_title_battery_charge"
        or kind == "replaceBattery" and "ads_ws_tip_title_replace_battery"
        or kind == "lubricate" and "ads_ws_tip_title_grease_action"
        or kind == "replaceFilter" and "ads_ws_tip_title_replace_filter"
        or kind == "repair" and "ads_ws_detail_repair"
        or kind == "replaceComponent" and "ads_ws_detail_replace"
        or kind == "componentTiers" and "ads_ws_tip_title_component_tiers"
        or kind == "componentStates" and "ads_ws_tip_title_component_states"
        or kind == "componentResource" and "ads_ws_detail_resource"
        or kind == "componentEfficiency" and "ads_ws_detail_efficiency"
        or kind == "componentStress" and "ads_ws_tip_title_component_stress"
        or kind == "componentWarranty" and "ads_ws_tip_title_component_warranty"
        or kind == "quickFix" and "ads_ws_detail_quick_fix"
        or kind == "additional" and "ads_ws_detail_repair"
        or kind == "maintenanceLevel" and "ads_inspection_tip_title_level"
        or kind == "topUp" and "ads_ws_tip_title_top_up"
        or kind == "replaceFluid" and "ads_ws_tip_title_replace_fluid"
        or kind == "maintenanceStates" and row.consumableKey == "battery" and "ads_ws_tip_title_battery_states"
        or kind == "maintenanceStates" and isGrease and "ads_inspection_tip_title_grease_states"
        or kind == "maintenanceStates" and filterKeys[row.consumableKey] and "ads_ws_tip_title_filter_states"
        or kind == "maintenanceStates" and "ads_inspection_tip_title_states"
        or isGrease and kind == "tiers" and "ads_inspection_tip_title_grease_types"
        or kind == "states" and isExternal and "ads_inspection_tip_title_clogging"
        or kind == "states" and isPart and "ads_inspection_tip_title_consumable_states"
        or "ads_inspection_tip_title_" .. kind
    check(title.text == (isExternal and (kind == "info" or kind == "states") and row.title or kind == "componentInfo" and row.name or g_i18n:getText(titleKey)), "header names the hovered parameter")
    check(math.abs(title.position[1] - 20 / 1920) < 0.00001, "horizontal padding is doubled")
    check(math.abs(popup.size[2] - title.position[2] - title.size[2] - 16 / 1080) < 0.00001, "header top padding is doubled")
    check(math.abs(popup.size[1] - dialog.fluidConditionTooltipSurface.size[1] - 4 / 1920) < 0.00001, "surface leaves a two-pixel border")
    check(dialog.fluidConditionTooltipLine1.position[2] + 22 / 1080 < divider.position[2], "divider separates header and body")
    check(divider.position[2] < title.position[2], "divider sits below the title")
    check(dialog.fluidConditionTooltipInfo.position[1] > title.position[1] + title.size[1], "information icon clears the title")
    local lastVisibleLine = nil
    for index = 1, dialog.fluidConditionTooltipLineCount or 24 do
        local line = dialog["fluidConditionTooltipLine" .. index]
        if line.visible then
            lastVisibleLine = line
            if (kind ~= "info" and kind ~= "componentInfo") or row.supported == false or isExternal then
                check(not line.textBold, "bold service hours never leak to another tooltip")
                check((line.textColor[1] == 1 and line.textColor[2] == 1 and line.textColor[3] == 1)
                    or (allowWarning and line.textColor[1] == ADS_Utils.COLOR_ORANGE[1])
                    or (row.harvestLubrication and kind == "tiers"),
                    "orange service note never leaks to another tooltip")
            end
        end
    end
    if kind == "info" and row.supported ~= false and not isExternal and not isGrease then
        local boldCount = 0
        for _, group in ipairs({{"fluidConditionTooltipLine", 24}, {"fluidConditionTooltipInline", inlineCount}}) do
            for index = 1, group[2] do
                local fragment = dialog[group[1] .. index]
                if fragment.visible and fragment.textBold then
                    boldCount = boldCount + 1
                    check(fragment.text:find("operating hours", 1, true), "bold span includes the value and its unit")
                    check(not fragment.text:find("[b]", 1, true), "formatting markup never reaches the GUI")
                end
            end
        end
        local expectedCount = replacementIntervals[row.consumableKey] == nil and 0
            or (isPart or row.consumableKey == "coolant") and 1
            or replacementIntervals[row.consumableKey == "motorOil" and "oilFilter" or "transmissionHydraulicOilFilter"] == nil and 1 or 2
        check(boldCount == expectedCount, "all recommended intervals are bold")
        for channel = 1, 4 do
            check(lastVisibleLine.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel], "service note is orange at the bottom")
        end
    end
    local text = popupText()
    if kind == "componentInfo" then checkComponentHeadings() end
    return text
end

do
    local oldHeaders, oldMaterial = ADS_Headers, ADS_Consumables.getFluidMaterialKey
    local header = {}
    ADS_Headers = {getProfile = function(vehicle) return vehicle == header and {} or nil end}
    ADS_Consumables.getFluidMaterialKey = function(vehicle, key)
        assert(vehicle == header and key == "hydraulicOil")
        return vehicle.material
    end
    for _, material in ipairs({"transmissionHydraulicOil", "hydraulicOil"}) do
        header.material = material
        local row = bind("hydraulicOil", true, true)
        row.owner = header
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
        local expected = material == "transmissionHydraulicOil" and "headerUttoOil" or "headerHydraulicOil"
        local text = hover("inspectionTitle")
        check(text:find("ads_inspection_tip_" .. expected .. "_info", 1, true),
            "header reservoir instructions follow the oil accepted by its filler")
        check(text:find("ads_inspection_tip_service_unconfigured", 1, true), "no combine service interval on a header")
    end
    ADS_Headers, ADS_Consumables.getFluidMaterialKey = oldHeaders, oldMaterial
end

for _, definition in ipairs({
    {"motorOil", true, "motorOil", "oil_darkened", "oil_degraded"},
    {"transmissionHydraulicOil", true, "hydraulicOil", "hydraulic_fluid_cloudy", "hydraulic_fluid_contaminated"},
    {"transmissionHydraulicOil", false, "transmissionOil", "hydraulic_fluid_cloudy", "hydraulic_fluid_contaminated"},
    {"coolant", true, "coolant", "coolant_inhibitors_low", "coolant_depleted"}
}) do
    local row = bind(definition[1], definition[2], true)
    check(fields.inspectionCondition.size[1] == 140 / 1920, "condition keeps its full width")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        check(hover(field):find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "name and icon explain the fluid")
    end
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local tierText = hover(field)
        local introPosition = tierText:find("ads_inspection_tip_intro_tiers", 1, true)
        local variantsPosition = tierText:find("ads_inspection_tip_" .. definition[3] .. "_tiers", 1, true)
        check(introPosition ~= nil and variantsPosition ~= nil and introPosition < variantsPosition,
            "class explanation precedes fluid-specific variants")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            local label = dialog["fluidConditionTooltipStatus" .. index]
            check(label.visible, "tier name is a separate colored prefix")
            for channel = 1, 4 do
                check(label.textColor[channel] == tierColors[tier][channel], "tier name uses its badge palette")
            end
        end
        check(not dialog.fluidConditionTooltipStatus4.visible, "unused status prefixes are cleared for tier help")
    end
    local text = hover("inspectionCondition")
    local introKey = definition[1] == "coolant" and "ads_inspection_tip_intro_coolant_states"
        or "ads_inspection_tip_intro_oil_states"
    local previousPosition = assert(text:find(introKey, 1, true))
    for index, status in ipairs({"serviceable", definition[4], "near_minimum", definition[5], "below_minimum", "absent"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previousPosition, "states follow the explanation in color groups: " .. status)
        previousPosition = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "tooltip status matches the inspection color")
        end
    end
    if definition[1] == "coolant" then
        check(text:find("ads_inspection_tip_coolant_below_minimum", 1, true), "coolant shortage explains cooling")
    end
    for _, field in ipairs({"inspectionHoursAction"}) do
        check(hover(field):find("ads_inspection_tip_hours", 1, true), "counter explain replacement hours")
    end
    check(hover("inspectionDrainAction"):find("ads_consumable_help_drain_shortcut", 1, true),
        "the drain icon explains the simplified action")
    row.capacity = "35.3 / 36.5 L"
    local levelText = hover("inspectionLevelContainer")
    check(not levelText:find("35.3 / 36.5 L", 1, true), "the volume stands on the card, not in the level tooltip")
    local previousPosition = assert(levelText:find("ads_inspection_tip_level_intro", 1, true))
    for index, color in ipairs({"green", "yellow", "red"}) do
        local position = levelText:find("ads_inspection_tip_level_" .. color, 1, true)
        check(position ~= nil and position > previousPosition, "level explanation follows the color order")
        previousPosition = position
        local status = ({"serviceable", "near_minimum", "below_minimum"})[index]
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
        for channel = 1, 4 do
            check(dialog["fluidConditionTooltipStatus" .. index].textColor[channel]
                == fields.inspectionCondition.textColor[channel], "level color words use the inspection palette")
        end
    end
    check(levelText:find("ads_inspection_tip_level_maximum", 1, true), "level help explains MAX")
    check(not dialog.fluidConditionTooltipStatus4.visible, "level help clears unused colored labels")
end

-- The second list shares the popup, but must use its own row and descriptions.
for _, definition in ipairs({
    {"airFilter", true, "airFilter", "airFilter", {"clean", "filter_loading", "filter_restricted", "dismantled"}},
    {"oilFilter", true, "oilFilter", "internalFilter", {"requires_disassembly", "dismantled"}},
    {"fuelFilter", true, "fuelFilter", "internalFilter", {"requires_disassembly", "dismantled"}},
    {"transmissionHydraulicOilFilter", true, "hydraulicOilFilter", "internalFilter", {"requires_disassembly", "dismantled"}},
    {"transmissionHydraulicOilFilter", false, "transmissionOilFilter", "internalFilter", {"requires_disassembly", "dismantled"}},
    {"battery", true, "battery", "battery", {"serviceable", "battery_oxidation", "battery_corrosion", "dismantled"}}
}) do
    local row = bind(definition[1], definition[2], true)
    check(cell.adsFluidTooltipRow == row, "filter list uses the current part, never stale fluid data")
    check(cell.adsFluidTooltipType == definition[3], "part name matches the vehicle capability")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "name and icon explain this part")
        local note = definition[4] == "internalFilter" and "ads_inspection_tip_internalFilter_note"
            or "ads_inspection_tip_consumable_note"
        check(text:find(note, 1, true), "part gets the appropriate maintenance disclaimer")
        if definition[1] == "battery" then
            check(text:find("ads_inspection_tip_service_battery", 1, true), "battery replacement follows condition")
            check(not text:find("operating hours", 1, true), "battery has no invented fixed service interval")
        elseif definition[1] == "oilFilter" then
            check(text:find("ads_inspection_tip_service_oilFilter 5.0 operating hours", 1, true), "oil filter uses its configured plan")
        end
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_" .. definition[4] .. "_states", 1, true))
    for index, status in ipairs(definition[5]) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "available part states follow their introduction")
        previous = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.filtersList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        check(label.visible, "part state is a colored prefix")
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "part state matches its inspection row color")
        end
    end
    check(not dialog["fluidConditionTooltipStatus" .. (#definition[5] + 1)].visible,
        "part tooltip clears unused fluid state labels")
    if definition[4] == "internalFilter" then
        check(text:find("ads_inspection_tip_filter_disassembly", 1, true), "internal filter explains removal")
        check(not text:find("ads_inspection_status_clean", 1, true), "internal filter does not expose hidden condition states")
    end
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local text = hover(field)
        local intro = assert(text:find("ads_inspection_tip_intro_" .. definition[4] .. "_tiers", 1, true))
        check(assert(text:find("ads_inspection_tip_" .. definition[4] .. "_tiers", 1, true)) > intro,
            "part-specific class introduction precedes its use cases")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            local label = dialog["fluidConditionTooltipStatus" .. index]
            for channel = 1, 4 do
                check(label.textColor[channel] == tierColors[tier][channel], "part tiers use the badge colors")
            end
        end
    end
    for _, field in ipairs({"inspectionHoursAction"}) do
        check(hover(field):find("ads_inspection_tip_consumable_hours", 1, true), "part counter explain recorded replacement")
    end
end

fields.inspectionRemoveAction = element(0.75, 0.03)
bind("airFilter", true, true)
check(hover("inspectionRemoveAction", "remove"):find("ads_consumable_help_remove_shortcut", 1, true),
    "the removal icon explains how to take the part")
fields.inspectionRemoveAction = nil
bind("airFilter", true, true)
replacementIntervals.airFilter = 2.5
displayScale = 12
check(hover("inspectionTitle"):find("30.0 operating hours", 1, true), "part service hours read the current settings and display scale")
replacementIntervals.airFilter = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_consumable_unconfigured", 1, true), "missing part plan uses no hardcoded interval")
replacementIntervals.airFilter, displayScale = 5, 1
bind("fuelFilter", true, false)
check(hover("inspectionCondition"):find("ads_inspection_tip_consumable_not_applicable", 1, true), "unsupported part explains N/A")

-- With both lists visible, the cursor must select the part list's own cell.
bind("airFilter", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.technicalFluidsList.absPosition[2] = 0.5
check(hover("inspectionTitle"):find("ads_inspection_tip_airFilter_info", 1, true), "visible fluid list does not steal hover from filters")
dialog.technicalFluidsList.absPosition[2] = 0.2

for _, key in ipairs({"radiator", "airIntake"}) do
    local row = bind(key, true, true)
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == key,
        "cooling list binds its own external target without a consumable key")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. key .. "_info", 1, true), "external name and icon explain the correct target")
        check(text:find("ads_inspection_tip_cleanfix_install", 1, true), "external purpose explains how to obtain CleanFix")
        check(text:find("ads_ws_additional_title / ads_ws_additional_section_upgrades / ads_ws_additional_reversible_cooling_fan_name", 1, true),
            "CleanFix instructions use the current localized workshop names")
        check(text:find("ads_inspection_tip_cleanfix_use", 1, true), "external purpose explains fan cleaning")
        check(not text:find("ads_inspection_tip_service_", 1, true), "external cleaning has no replacement schedule")
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_" .. key .. "_states", 1, true))
    for index, status in ipairs({"clean", "slightly_dirty", "dirty", "critically_clogged"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "external states follow their introduction in severity order")
        previous = position
        check(text:find("ads_inspection_tip_" .. key .. "_" .. status, 1, true), "external state explanation matches the target")
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.coolingAndAirList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        check(label.visible, "external state label is visible")
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "external state label matches the row palette")
        end
    end
    check(not dialog.fluidConditionTooltipStatus5.visible and not dialog.fluidConditionTooltipStatus6.visible,
        "external state help clears old fluid labels")
    bind(key, true, false)
    check(hover("inspectionCondition"):find("ads_inspection_tip_external_not_applicable", 1, true), "unsupported external target explains N/A")
end

bind("radiator", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.5, 0.4
check(hover("inspectionIcon"):find("ads_inspection_tip_radiator_info", 1, true), "other visible lists do not steal radiator hover")
bind("airIntake", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound cooling row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_airIntake_info", 1, true), "rebound cooling row explains the new target")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.2, 0.2

for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication", "ptoLubrication"}) do
    local row = bind(key, true, true)
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == key, "lubrication rows bind their current point")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. key .. "_info", 1, true), "grease purpose matches the point")
        check(text:find("ads_inspection_tip_grease_wear", 1, true), "grease purpose explains when extra wear appears")
        check(not text:find("[g=", 1, true) and not text:find("[/g]", 1, true), "grease color markup never reaches the GUI")
        for tier, name in pairs({PREMIUM = "Bearing grease", ORIGINAL = "heavy-duty MoS2 grease", LIZARD = "universal grease"}) do
            local found = false
            for _, group in ipairs({{"fluidConditionTooltipLine", 24}, {"fluidConditionTooltipInline", inlineCount}}) do
                for index = 1, group[2] do
                    local fragment = dialog[group[1] .. index]
                    if fragment.visible and fragment.text:find(name, 1, true) then
                        found = true
                        check(not fragment.textBold, "grease coloring does not inherit bold service hours")
                        for channel = 1, 4 do
                            check(fragment.textColor[channel] == tierColors[tier][channel],
                                "grease prose uses green universal, blue heavy-duty and violet bearing")
                        end
                    end
                end
            end
            check(found, "all three grease names render as complete colored spans")
        end
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_grease_states", 1, true))
    for index, status in ipairs({"lubricated", "lubricant_low", "lubrication_required"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "grease states follow their introduction in severity order")
        previous = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.lubricationList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel], "grease states match row colors")
        end
    end
    check(not dialog.fluidConditionTooltipStatus4.visible, "grease states clear old external labels")
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_intro_grease_types", 1, true), "grease badge explains types instead of fluid grades")
        check(text:find("ads_inspection_tip_grease_mixing", 1, true), "grease badge explains mixtures and purging")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            for channel = 1, 4 do
                check(dialog["fluidConditionTooltipStatus" .. index].textColor[channel] == tierColors[tier][channel],
                    "grease type descriptions use the requested palette")
            end
        end
    end
end

do
    local previous = ADS_Headers
    ADS_Headers = {getProfile = function(vehicle) return vehicle.headerProfile end}
    for _, example in ipairs({
        {name = "implementChainLubrication"},
        {name = "headerDriveChain", profile = {chainDrive = true}},
        {name = "headerFeedChain", profile = {chainDrive = false}}
    }) do
        dialog.vehicle.headerProfile = example.profile
        bind("implementChainLubrication", true, true)
        local text = hover("inspectionTitle")
        check(text:find("ads_inspection_tip_" .. example.name .. "_info", 1, true), "chain help follows its role")
        check(text:find("ads_chain_oil_hand_service", 1, true), "chain help explains the oiler and bottle")
        check(not text:find("ads_inspection_tip_grease_wear", 1, true), "chain help omits grease recommendations")
        if example.profile ~= nil then
            check(not text:find("implementChainLubrication_info", 1, true), "header help omits the meter drive")
        end
        local condition = hover("inspectionCondition")
        check(condition:find("ads_chain_oil_state_lubrication_required", 1, true), "chain states explain low oil")
    end
    dialog.vehicle.headerProfile, ADS_Headers = nil, previous
end

do
    ADS_Consumables.getHarvestLubricationComponent = function(vehicle, key)
        if key == "harvestProcessingLubrication" then return vehicle.processingComponent end
    end
    ADS_Consumables.getGreaseShares = function() return {PREMIUM = 0.8, LIZARD = 0.2, ORIGINAL = 0} end
    dialog.vehicle.processingComponent = "threshingSeparationUnit"
    local row = bind("harvestProcessingLubrication", true, true)
    row.harvestLubrication = true
    check(hover("inspectionTitle"):find("ads_inspection_tip_threshingSeparationUnit_lubrication_info", 1, true),
        "inspection explains the current harvester's processing component")
    local mixture = hover("tierBadge")
    check(mixture:find("ads_grease_type_premium", 1, true) and mixture:find("ads_grease_type_lizard", 1, true),
        "inspection names the two actual greases in the mixture")
    check(not mixture:find("ads_grease_type_original", 1, true), "inspection omits grease outside the mixture")
end

-- Other lists stay visible in the real dialog; they must not steal the final panel's hover.
bind("chassisLubrication", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.coolingAndAirList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2], dialog.coolingAndAirList.absPosition[2] = 0.5, 0.4, 0.3
hover("inspectionTitle")
bind("hitchLubrication", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound grease row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_hitchLubrication_info", 1, true), "rebound grease row explains the new point")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2], dialog.coolingAndAirList.absPosition[2] = 0.2, 0.2, 0.2

for _, definition in ipairs({{"findingsNone", false, "none"}, {"findingsSuspicious", true, "suspicious"}}) do
    local row = bind(definition[1], true, true)
    check(row.hasSuspiciousSymptoms == definition[2], "finding builder records whether an external symptom exists")
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == "findings", "finding row binds its result to the popup")
    for _, field in ipairs({"findingIcon", "findingText"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_findings_" .. definition[3], 1, true), "finding icon and text explain their actual result")
        check(not text:find("ads_inspection_tip_findings_" .. (definition[2] and "none" or "suspicious"), 1, true),
            "finding explanation does not mix clean and suspicious outcomes")
        for index = 1, 6 do
            check(not dialog["fluidConditionTooltipStatus" .. index].visible, "finding help clears old colored state prefixes")
        end
        for index = 1, inlineCount do
            check(not dialog["fluidConditionTooltipInline" .. index].visible, "finding help clears old styled inline runs")
        end
    end
    row.isImplement = true
    check(hover("findingText"):find("ads_inspection_tip_implement_findings_" .. definition[3], 1, true),
        "implement finding uses the walk-around and zone inspection help")
end

bind("findingsNone", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.coolingAndAirList:setVisible(true)
dialog.lubricationList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.6, 0.5
dialog.coolingAndAirList.absPosition[2], dialog.lubricationList.absPosition[2] = 0.4, 0.3
hover("findingText")
bind("findingsSuspicious", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound finding row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_findings_suspicious", 1, true), "rebound finding row shows the detected-sign explanation")
dialog.activeTooltipRow.hasSuspiciousSymptoms = false
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "changed finding result resets help even on the same row")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_findings_none", 1, true), "changed finding result does not retain an old warning")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.2, 0.2
dialog.coolingAndAirList.absPosition[2], dialog.lubricationList.absPosition[2] = 0.2, 0.2

check(#dialog.fluidConditionTooltipBox.createdInlineElements == inlineCount,
    "missing inline elements are created once and reused by every tooltip")
for index = 1, inlineCount do
    check(dialog["fluidConditionTooltipInline" .. index].parent == dialog.fluidConditionTooltipBox,
        "inline fragments belong to the popup")
end

-- Display scaling applies to the recommendation, never the underlying interval.
bind("motorOil", true, true)
check(hover("inspectionTitle"):find("5.0 operating hours / 5.0 operating hours", 1, true), "oil and filter recommendation use the plan")
displayScale = 12
check(hover("inspectionTitle"):find("60.0 operating hours / 60.0 operating hours", 1, true), "IOT display scale matches the hour counter")
check(replacementIntervals.motorOil == 5, "IOT leaves real service hours untouched")
displayScale = 1
replacementIntervals.motorOil = 2.5
check(hover("inspectionTitle"):find("2.5 operating hours / 5.0 operating hours", 1, true), "reopened help reads updated recommendations")
replacementIntervals.oilFilter = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_fluid_only 2.5 operating hours", 1, true), "missing filter plan uses fluid-only guidance")
replacementIntervals.motorOil = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_unconfigured", 1, true), "missing fluid plan has no hardcoded interval")
replacementIntervals.motorOil, replacementIntervals.oilFilter = 5, 5

-- A list may rebind the same elements while the cursor stays still.
bind("motorOil", true, true)
hover("inspectionTitle")
bind("coolant", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "recycled row resets the popup")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_coolant_info", 1, true), "recycled row explains its new fluid")

bind("motorOil", true, false)
check(hover("inspectionCondition"):find("ads_inspection_tip_fluid_not_applicable", 1, true), "unsupported fluid explains N/A")
fields.tierBadge:setVisible(false)
fields.tierBadgeText:setVisible(false)
g_lastMousePosX = 0.155
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "hidden badges have no hover target")

bind("motorOil", true, true)
hover("inspectionTitle")
g_gui.currentListener = {target = {}}
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "modal window hides help")
g_gui.currentListener = {target = dialog}
hover("inspectionIcon")
showCursor = false
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "hidden cursor hides help")
showCursor = true
hover("inspectionIcon")
hoveredCell = nil
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "empty list space hides help")
hoveredCell = cell
hover("inspectionIcon")
g_lastMousePosX = 0.95
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "outside visible list hides help")

dialog.filtersData = {{consumableKey = "airFilter", title = "filter"}}
local filterCell = {getAttribute = function() return nil end}
dialog:populateCellForItemInSection(dialog.filtersList, 1, 1, filterCell)
check(filterCell.adsFluidTooltipRow == dialog.filtersData[1], "filter rows bind their own tooltip data")

-- Rebinding a visible cell in either mode updates actions and the space they use.
do
    local columns = {}
    for _, name in ipairs({"inspectionCondition",
        "inspectionLevelContainer", "inspectionHoursAction"}) do
        columns[name] = element(0, 0.03)
    end
    local serviceCell = {size = {330 / 1920, 120 / 1080}, getAttribute = function(_, name) return columns[name] end}
    columns.inspectionDrainAction = element(285 / 1920, 30 / 1920)
    columns.inspectionLevelContainer = element(15 / 1920, 300 / 1920)
    columns.inspectionHoursAction = element(231 / 1920, 84 / 1920)
    local function checkCard()
        check(columns.inspectionLevelContainer.position[1] == 15 / 1920, "bar stays on its own line")
        check(columns.inspectionHoursAction.position[1] == 231 / 1920 and columns.inspectionHoursAction.text == "4.2 h", "hours button shows the replacement reading")
    end
    local fluidRow = {consumableKey = "motorOil", supported = true, showBar = true, replacement = "4.2 h"}
    dialog.technicalFluidsData = {fluidRow}
    local function bindFluid()
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, serviceCell)
    end
    bindFluid()
    checkCard()
    check(columns.inspectionDrainAction.visible and columns.inspectionHoursAction.visible, "enabled fluid actions")
    local drained
    ADS_DrainFluidDialog = {show = function(vehicle, key) drained = {vehicle, key} end}
    dialog:onClickDrain(columns.inspectionDrainAction)
    check(drained and drained[1] == dialog.vehicle and drained[2] == "motorOil", "icon opens the correct drain dialog")
    ADS_DrainFluidDialog = nil
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
    bindFluid()
    check(not columns.inspectionDrainAction.visible and columns.inspectionHoursAction.visible, "manual mode keeps the hours button")
    checkCard()
    local opened
    ADS_ReplacementHoursDialog = {show = function(vehicle, key) opened = {vehicle, key} end}
    dialog:onClickReplacementHours(columns.inspectionHoursAction)
    check(opened and opened[1] == dialog.vehicle and opened[2] == fluidRow.consumableKey,
        "the hours button opens replacement hours in manual mode")
    fluidRow.owner = {}
    bindFluid()
    dialog:onClickReplacementHours(columns.inspectionHoursAction)
    check(opened[1] == fluidRow.owner, "the counter targets the attached implement")
    fluidRow.owner = nil
    bindFluid()
    dialog:onClickReplacementHours(columns.inspectionHoursAction)
    check(opened[1] == dialog.vehicle, "recycled counter returns to the vehicle")
    ADS_ReplacementHoursDialog = nil
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
    fluidRow.supported = false
    bindFluid()
    check(not columns.inspectionDrainAction.visible,
        "restored layout keeps the button hidden for an unsupported fluid")

    columns.inspectionDrainAction = nil
    columns.inspectionRemoveAction = element(0, 0.04)
    local filterRow = {consumableKey = "fuelFilter", supported = true, installed = true}
    dialog.filtersData = {filterRow}
    local function bindFilter()
        dialog:populateCellForItemInSection(dialog.filtersList, 1, 1, serviceCell)
    end
    bindFilter()
    check(columns.inspectionHoursAction.position[1] == 528 / 1920, "simplified mode aligns replacement hours")
    check(columns.inspectionRemoveAction.visible and columns.inspectionRemoveAction.adsConsumableKey == "fuelFilter",
        "an installed fuel filter can be removed from the menu")
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
    bindFilter()
    check(not columns.inspectionRemoveAction.visible and columns.inspectionHoursAction.visible, "manual filter row keeps the hours button")
    check(columns.inspectionHoursAction.position[1] == 570 / 1920, "manual mode aligns the replacement counter")
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
    filterRow.installed = false
    bindFilter()
    check(columns.inspectionHoursAction.position[1] == 528 / 1920
        and not columns.inspectionRemoveAction.visible and not columns.inspectionHoursAction.visible,
        "rebinding an empty slot restores columns and hides its actions")
end

-- Reuse one card across reports with different fluid counts. The template
-- drives list offsets while the bound card owns the actual draw geometry.
do
    local oldServicePoints = ADS_ServicePoints
    dofile("scripts/core/ADS_ServicePoints.lua")
    local template = element(0, 0)
    local list = element(0, 1366 / 1920)
    list.listItemSpacing = 10 / 1920
    list.cellDatabase = {technicalFluidsRowTemplate = template}
    local report = setmetatable({vehicle = {}, technicalFluidsList = list}, {__index = ADS_InspectionDialog})
    local attrs, card = {}, element(0, 0)
    local cardXml = assert(xml:match('name="technicalFluidsRowTemplate".-</ListItem>'))
    for name in cardXml:gmatch('name="([^"]+)"') do attrs[name] = element(0, 0) end
    card.getAttribute = function(_, name) return attrs[name] end
    for _, count in ipairs({2, 5, 3, 4, 6}) do
        report.technicalFluidsData = {}
        for i = 1, count do
            report.technicalFluidsData[i] = {consumableKey = "motorOil", showBar = true, value = 0.8, barMode = "dipstick",
                capacity = "4.8 / 6.0 L"}
        end
        report:updateFluidCardLayout()
        report:populateCellForItemInSection(list, 1, 1, card)
        local width = template.size[1]
        check(math.abs(count * width + (count - 1) * list.listItemSpacing - list.size[1]) < 1e-6,
            "fluid cards fill the available width")
        check(math.abs(card.size[1] - width) < 1e-6 and card.size[2] == 120 / 1080
            and math.abs(attrs.fluidBorder.size[1] - width) < 1e-6, "each fluid has its own frame")
        local volume, counter = attrs.inspectionVolumeSurface, attrs.inspectionHoursAction
        check(attrs.inspectionVolume.text == "4.8 / 6.0 L" and volume.visible
            and volume.position[1] == counter.position[1] and volume.size[1] == counter.size[1],
            "the volume lines up with the replacement counter")
        local bar = attrs.inspectionLevelTrack.size[1]
        check(math.abs(bar + 27 / 1920 - volume.position[1]) < 1e-6
            and math.abs(attrs.inspectionMinMarker.position[1] + 1 / 1920 - bar * 0.609375) < 1e-6
            and math.abs(attrs.inspectionMinLabel.position[1] + 12 / 1920 - bar * 0.609375) < 1e-6
            and math.abs(attrs.inspectionMaxMarker.position[1] + 1 / 1920 - bar * 0.85) < 1e-6,
            "scale limits follow the resized track")
        local oilWidth = attrs.inspectionLevelFill.size[1]
        report.technicalFluidsData[1].consumableKey = "coolant"
        report:populateCellForItemInSection(list, 1, 1, card)
        check(math.abs(attrs.inspectionMinMarker.position[1] + 1 / 1920 - bar * 0.65) < 1e-6
            and math.abs(attrs.inspectionMinLabel.position[1] + 12 / 1920 - bar * 0.65) < 1e-6
            and math.abs(oilWidth - bar * 0.65) < 1e-6 and attrs.inspectionLevelFill.size[1] == oilWidth,
            "rebinding at the same level moves MIN but keeps the fill width")
        check(math.abs(attrs.inspectionDrainAction.position[1] + 45 / 1920 - width) < 1e-6
            and counter.position[1] + counter.size[1] < width, "actions fit the narrowest card")
    end
    ADS_ServicePoints = oldServicePoints
end

-- Workshop Maintenance uses the same content and renderer with its own field names.
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
local inspection = dialog
local workshop = setmetatable({vehicle = inspection.vehicle, isDialogOpen = true, activePage = "maintenance",
    expandedServiceRows = {}, orderSelection = {}, orderQualityById = {}, orderList = {}, orderListItems = {},
    isManageList = function() return false end}, {__index = ADS_WorkshopDialog})
for name, value in pairs(inspection) do
    if name:find("fluidConditionTooltip", 1, true) == 1 then workshop[name] = value end
end
workshop.maintenanceList = element(0, 0.9)
workshop.maintenanceList.getElementAtScreenPosition = function() return hoveredCell end
workshop.overviewList = element(0, 0.9)
workshop.overviewList.getElementAtScreenPosition = function() return hoveredCell end
fields.partIcon, fields.partName = fields.inspectionIcon, fields.inspectionTitle
fields.replacementHours, fields.replacementHoursSurface = element(0.30, 0.03), element(0.30, 0.03)
fields.statusIcon, fields.partStatus = element(0.78, 0.02), element(0.81, 0.08)
-- The existing geometry assertions exercise the real workshop hover adapter.
workshop.updateFluidConditionTooltip = ADS_WorkshopDialog.updateConsumableTooltip
workshop.hideFluidConditionTooltip = ADS_ConsumableTooltip.hide
dialog = workshop
g_gui.currentListener = {target = workshop}
local cloneOverviewRow
local registerTooltipItem
local setTooltipExclusiveActions
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_WorkshopDialog.buildServiceData, index)
    if name == "cloneServiceRow" then cloneOverviewRow = value end
    if name == "registerOrderItem" then registerTooltipItem = value end
    if name == "setExclusiveActions" then setTooltipExclusiveActions = value end
    if name == nil then break end
end
check(cloneOverviewRow ~= nil, "exercise the actual Overview row clone")
ADS_Maintenance.PROCEDURE_TYPES = {REPLACE_COMPONENT = "replaceComponent", TOP_UP_FLUID = "topUpFluid",
    REPLACE_FLUID = "replaceFluid", REPLACE_CONSUMABLE = "replaceConsumable", LUBRICATE = "lubricate",
    QUICK_FIX_COMPONENT = "quickFixComponent"}
ADS_Maintenance.WORK_ORDER_STATUS = {RUNNING = "running"}
local tooltipQuote = {allowed = true}
ADS_Maintenance.quoteProcedure = function() return tooltipQuote end
ADS_Maintenance.isAdditionalWorkInstalledReason = function(reason)
    check(reason == "workshopFeatureMissing", "the additional-work tooltip checks the actual refusal")
    return false
end
ADS_Workshop = {
    getContext = function() return {} end, getContextSignature = function() return "fixture" end,
    formatReason = function(reason) return "Reason: " .. reason end,
    getQualitySource = function() return "workshop" end
}
ADS_PlayerWorkshop = {isSelfService = function() return false end}
local tooltipTopUpItem = registerTooltipItem({id = "tooltip_topUp", name = "Top up", procedureType = "topUpFluid", targetId = "motorOil"})
registerTooltipItem({id = "tooltip_replace", name = "Replace", procedureType = "replaceFluid", targetId = "motorOil"})
registerTooltipItem({id = "tooltip_filter", procedureType = "replaceConsumable", targetId = "airFilter"})
registerTooltipItem({id = "tooltip_battery", procedureType = "replaceConsumable", targetId = "battery"})
local tooltipGreaseItem = registerTooltipItem({id = "tooltip_grease", procedureType = "lubricate", targetId = "chassisLubrication"})
local function bindWorkshop(key, hydraulics, expanded, page)
    workshop.vehicle.hydraulics = hydraulics
    workshop.activePage = page or "maintenance"
    local row = {consumableKey = key, name = key, icon = "consumables/" .. key .. ".dds",
        expansionKey = "consumable:" .. key, replacementHours = not greaseKeys[key] and "2.0 h" or nil,
        status = "normal", statusIcon = "workshop_status_normal.dds"}
    row.detailKind = filterKeys[key] and "filter" or greaseKeys[key] and "lubrication" or key == "battery" and "battery" or "fluid"
    workshop.maintenanceSections = {{items = {row}}}
    local list = workshop.maintenanceList
    if workshop.activePage == "overview" then
        row = cloneOverviewRow(row)
        workshop.overviewSections = {{items = {row}}}
        list = workshop.overviewList
    end
    workshop.activeTooltipRow = row
    workshop.expandedServiceRows = {[row.expansionKey] = expanded == true}
    workshop:populateCellForItemInSection(list, 1, 1, cell)
    return row
end

for _, page in ipairs({"maintenance", "overview"}) do
    workshop.vehicle.processingComponent = "forageChoppingUnit"
    bindWorkshop("harvestProcessingLubrication", true, false, page)
    check(hover("partName"):find("ads_inspection_tip_forageChoppingUnit_lubrication_info", 1, true),
        "workshop help follows the processing component even when the point key is shared")
end

-- Both menus show service instructions on the name and icon, using the
-- vehicle's drain equipment and the current shortcut setting.
do
    local getText = g_i18n.getText
    local helpText = {
        ads_consumable_help_drain_plug = "Use the ratchet on %s.",
        ads_consumable_help_drain_hose = "Use %s at %s.",
        ads_consumable_help_drain_unavailable = "No manual drain point.",
        ads_consumable_help_drain_shortcut = "In the report use %s.",
        ads_consumable_help_remove_pliers = "Use filter pliers at %s and choose %s.",
        ads_consumable_help_remove_hand = "Open %s and pick the point for %s.",
        ads_consumable_help_remove_safety = "Turn off the ignition.",
        ads_consumable_help_remove_shortcut = "In the report use %s with empty hands.",
        ads_inspection_action_drain = "Drain",
        ads_inspection_action_remove = "Remove",
        ads_drain_hoses = "Drain hoses",
        ads_field_filter_remove = "Unscrew filter",
        ads_service_points_dismantle_parts = "Remove air filter and battery"
    }
    g_i18n.getText = function(self, key) return helpText[key] or getText(self, key) end
    ADS_ServicePoints = {getDrainOffset = function(vehicle, key)
        return vehicle.drainUnavailable ~= key and {0, 0, 0} or nil
    end}
    ADS_DrainHose = {hasHose = function(vehicle, key) return vehicle.hoseFluid == key end}

    dialog, g_gui.currentListener.target = inspection, inspection
    for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "hydraulicOil", "coolant"}) do
        bind(key, true, true)
        ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
        local text = hover("inspectionTitle")
        check(text:find("Use the ratchet on " .. key, 1, true) and not text:find("In the report use Drain", 1, true),
            "physical plug instructions name the fluid and omit the disabled shortcut")
        inspection.vehicle.hoseFluid = key
        ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
        text = hover("inspectionIcon")
        check(text:find("Use Drain hoses at " .. key, 1, true) and text:find("In the report use Drain", 1, true)
            and not text:find("ratchet", 1, true), "a hose replaces the plug instructions for that fluid")
        inspection.vehicle.hoseFluid = nil
    end
    inspection.vehicle.drainUnavailable = "motorOil"
    bind("motorOil", true, true)
    check(hover("inspectionTitle"):find("No manual drain point", 1, true), "a missing point gets its own explanation")
    inspection.vehicle.drainUnavailable = nil
    bind("coolant", true, false)
    check(not hover("inspectionTitle"):find("Use the ratchet", 1, true), "unsupported fluids get no service steps")

    dialog, g_gui.currentListener.target = workshop, workshop
    workshop.vehicle.hoseFluid = "hydraulicOil"
    bindWorkshop("hydraulicOil", true, false)
    check(hover("partName"):find("Use Drain hoses at hydraulicOil", 1, true), "workshop resolves hose instructions too")
    workshop.vehicle.hoseFluid = nil
    for _, key in ipairs({"fuelFilter", "oilFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
        bindWorkshop(key, true, false)
        local text = hover("partName")
        check(text:find("Use filter pliers at " .. key, 1, true) and text:find("Unscrew filter", 1, true),
            "each internal filter uses the pliers instructions")
    end
    for _, key in ipairs({"airFilter", "battery"}) do
        bindWorkshop(key, true, false)
        local text = hover("partIcon")
        check(text:find("Remove air filter and battery", 1, true) and text:find("point for " .. key, 1, true)
            and text:find("In the report use Remove with empty hands", 1, true),
            "air filter and battery explain the hand removal and the shortcut")
    end

    ADS_ServicePoints, ADS_DrainHose = nil, nil
    g_i18n.getText = getText
end

for _, definition in ipairs({
    {"motorOil", true, "motorOil"}, {"transmissionHydraulicOil", true, "hydraulicOil"},
    {"transmissionHydraulicOil", false, "transmissionOil"}, {"coolant", true, "coolant"},
    {"airFilter", true, "airFilter"}, {"oilFilter", true, "oilFilter"}, {"fuelFilter", true, "fuelFilter"},
    {"transmissionHydraulicOilFilter", true, "hydraulicOilFilter"},
    {"transmissionHydraulicOilFilter", false, "transmissionOilFilter"}, {"battery", true, "battery"},
    {"workUnitLubrication", true, "workUnitLubrication"}, {"chassisLubrication", true, "chassisLubrication"},
    {"loaderLubrication", true, "loaderLubrication"}, {"hitchLubrication", true, "hitchLubrication"},
    {"ptoLubrication", true, "ptoLubrication"}
}) do
    for _, expanded in ipairs({false, true}) do
        for _, page in ipairs({"maintenance", "overview"}) do
            local row = bindWorkshop(definition[1], definition[2], expanded, page)
            check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == definition[3], "maintenance cell binds its consumable")
            for _, field in ipairs({"partIcon", "partName"}) do
                check(hover(field):find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "workshop icon/name reuses inspection purpose")
            end
            local typeKey = greaseKeys[definition[1]] and "ads_inspection_tip_intro_grease_types"
                or definition[1] == "airFilter" and "ads_inspection_tip_intro_airFilter_tiers"
                or definition[1] == "battery" and "ads_inspection_tip_intro_battery_tiers"
                or definition[1]:find("Filter") and "ads_inspection_tip_intro_internalFilter_tiers" or "ads_inspection_tip_intro_tiers"
            for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
                check(hover(field):find(typeKey, 1, true), "workshop type badge reuses the consumable-specific explanation")
            end
            if not greaseKeys[definition[1]] then
                local key = (definition[1] == "motorOil" or definition[1] == "transmissionHydraulicOil" or definition[1] == "coolant")
                    and "ads_inspection_tip_hours" or "ads_inspection_tip_consumable_hours"
                for _, field in ipairs({"replacementHours", "replacementHoursSurface"}) do
                    check(hover(field):find(key, 1, true), "workshop counter and surface reuse replacement-hour help")
                end
            end
            local fluid = definition[1] == "motorOil" or definition[1] == "transmissionHydraulicOil" or definition[1] == "coolant"
            for _, field in ipairs({"statusIcon", "partStatus"}) do
                if fluid then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_fluid_states_intro", 1, true), "fluid status starts with the confirmed-data explanation")
                    check(text:find("ads_ws_tip_fluid_states_note", 1, true), "fluid status ends with replacement priority and both readings")
                    check(text:find("ads_ws_tip_" .. definition[3] .. "_topUp", 1, true), "low-level consequences match the fluid")
                    check(text:find("ads_ws_tip_" .. definition[3] .. "_replace", 1, true), "quality consequences match the fluid")
                    local previous = 0
                    for statusIndex, status in ipairs({
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"topUp", "ads_state_fluid_overall_top_up_required", {0.9, 0.16, 0.12, 1}},
                        {"replace", "ads_ws_component_status_replacement", {0.9, 0.16, 0.12, 1}},
                        {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    }) do
                        local position = text:find("ads_ws_tip_fluid_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "service states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "status labels match the workshop row")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "status labels use the workshop palette")
                        end
                    end
                    check(not workshop.fluidConditionTooltipStatus6.visible, "fluid service help clears unused status labels")
                elseif filterKeys[definition[1]] then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_filter_states_intro", 1, true), "filter status explains confirmed data and ageing")
                    check(text:find("ads_ws_tip_filter_effect_" .. definition[1], 1, true), "filter status uses its own contamination effects")
                    local statuses = {
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"replace", "ads_ws_component_status_replacement", {0.9, 0.16, 0.12, 1}},
                        -- The air filter comes off by hand, the others with the filter pliers.
                        {"dismantled", "ads_ws_component_status_dismantled", {0.9, 0.16, 0.12, 1}}
                    }
                    if definition[1] == "airFilter" then
                        check(text:find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "air filter help explains blowing out and periodic replacement")
                    else
                        check(not text:find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "internal filters do not offer air-filter cleaning")
                    end
                    statuses[#statuses + 1] = {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    local previous = 0
                    for statusIndex, status in ipairs(statuses) do
                        local position = text:find("ads_ws_tip_filter_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "filter states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "filter status labels match the workshop row")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "filter statuses use the workshop palette")
                        end
                    end
                    check(not workshop["fluidConditionTooltipStatus" .. (#statuses + 1)].visible, "unused filter status prefixes are cleared")
                    check(not text:find("ads_ws_tip_fluid_state_", 1, true), "fluid recommendations never leak into filter help")
                elseif greaseKeys[definition[1]] then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_grease_states_intro", 1, true), "grease status explains use, drying and washout")
                    local previous = 0
                    for statusIndex, status in ipairs({
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"lubricate", "ads_state_lubrication_level_required", {0.9, 0.16, 0.12, 1}},
                        {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    }) do
                        local position = text:find("ads_ws_tip_grease_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "grease states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "grease status labels match the workshop")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "grease status colors match the row palette")
                        end
                    end
                    check(not workshop.fluidConditionTooltipStatus5.visible, "unused grease status prefixes are cleared")
                    check(not text:find("ads_ws_tip_filter_state_", 1, true) and not text:find("ads_ws_tip_fluid_state_", 1, true),
                        "grease help does not reuse filter or fluid states")
                elseif definition[1] == "battery" then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_battery_states_intro", 1, true), "battery status distinguishes wear from charge")
                    local previous = 0
                    for statusIndex, status in ipairs({
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"replace", "ads_ws_component_status_replacement", {0.9, 0.16, 0.12, 1}},
                        {"dismantled", "ads_ws_component_status_dismantled", {0.9, 0.16, 0.12, 1}},
                        {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    }) do
                        local position = text:find("ads_ws_tip_battery_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "battery states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "battery status labels match the workshop")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "battery status colors match the row palette")
                        end
                    end
                    check(not workshop.fluidConditionTooltipStatus6.visible, "unused battery status prefixes are cleared")
                    check(not text:find("ads_ws_tip_filter_state_", 1, true), "battery help never offers filter states")
                else
                    g_lastMousePosX, g_lastMousePosY = fields[field].absPosition[1] + 0.005, 0.21
                    workshop:updateConsumableTooltip(500)
                    workshop:updateConsumableTooltip(500)
                    check(not workshop.fluidConditionTooltipBox.visible, "filter and fluid service help is not shown for battery or grease")
                end
            end
        end
    end
end
-- Expanded metric labels, bars and values share help; an action surface covers
-- every child, so moving between the title, price and button keeps one popup.
workshop.maintenanceList.absSize[2] = 0.7
workshop.overviewList.absSize[2] = 0.7
local fluidHelpFields = {"metricOneLabel", "metricOneBarTrack", "metricOneValue",
    "metricTwoLabel", "metricTwoBarTrack", "metricTwoValue", "primaryActionSurface", "secondaryActionSurface"}
for index, name in ipairs(fluidHelpFields) do
    local x = index <= 6 and ({0.01, 0.12, 0.29})[(index - 1) % 3 + 1] or index == 7 and 0.38 or 0.62
    fields[name] = element(x, index <= 6 and 0.08 or 0.22)
    fields[name].absPosition[2] = index <= 3 and 0.3 or index <= 6 and 0.4 or 0.3
    if index > 6 then fields[name].absSize[2] = 0.18 end
end
fields.primaryAction, fields.secondaryAction = element(0.40, 0.18), element(0.64, 0.18)
fields.primaryAction.absPosition[2], fields.secondaryAction.absPosition[2] = 0.32, 0.32
fields.primaryActionCartSurface, fields.secondaryActionCartSurface = element(0.4, 0.18), element(0.64, 0.18)
local function bindFluidHelp(key, hydraulics, expanded, page)
    local row = bindWorkshop(key, hydraulics, expanded, page)
    row.primaryActionKind, row.secondaryActionKind = "topUp", "replaceFluid"
    row.primaryId, row.secondaryId = "tooltip_topUp", "tooltip_replace"
    for _, name in ipairs(fluidHelpFields) do fields[name]:setVisible(expanded) end
    fields.primaryAction:setVisible(true)
    fields.secondaryAction:setVisible(true)
    fields.primaryActionCartSurface:setVisible(false)
    fields.secondaryActionCartSurface:setVisible(false)
    return row
end
for _, definition in ipairs({{"motorOil", true}, {"transmissionHydraulicOil", true},
    {"transmissionHydraulicOil", false}, {"coolant", true}}) do
    for _, expanded in ipairs({false, true}) do
        for _, page in ipairs({"maintenance", "overview"}) do
            bindFluidHelp(definition[1], definition[2], expanded, page)
            local topUp = hover("primaryAction", "topUp")
            local replace = hover("secondaryAction", "replaceFluid")
            check(topUp:find("ads_ws_tip_fluid_top_up", 1, true), "compact top-up uses the agreed explanation")
            check(replace:find("ads_ws_tip_fluid_replace", 1, true), "compact replacement uses the agreed explanation")
            check(topUp:find("ads_ws_tip_fluid_action_note", 1, true) and replace:find("ads_ws_tip_fluid_action_note", 1, true),
                "both actions explain order planning and required materials")
            if expanded then
                check(hover("primaryActionSurface", "topUp") == topUp, "the entire top-up card and button share the same help")
                check(hover("secondaryActionSurface", "replaceFluid") == replace, "the entire replacement card and button share the same help")
                hover("primaryActionSurface", "topUp")
                for _, point in ipairs({{0.4, 0.46}, {0.45, 0.38}, {0.5, 0.31}, {0.59, 0.35}}) do
                    g_lastMousePosX, g_lastMousePosY = point[1], point[2]
                    workshop:updateConsumableTooltip(16)
                    check(workshop.fluidConditionTooltipBox.visible, "moving within the card keeps its tooltip open")
                end
                local effect = definition[1] == "coolant" and "coolant" or "oil"
                for _, name in ipairs({"metricOneLabel", "metricOneBarTrack", "metricOneValue"}) do
                    local text = hover(name, "maintenanceLevel")
                    check(text:find("ads_ws_tip_fluid_level", 1, true), "level label, bar and value explain the level")
                    check(text:find("ads_ws_tip_" .. effect .. "_level_effect", 1, true), "low-level consequences match the fluid")
                    check(text:find("ads_ws_tip_fluid_reading_note", 1, true), "level help explains the age of confirmed data")
                end
                for _, name in ipairs({"metricTwoLabel", "metricTwoBarTrack", "metricTwoValue"}) do
                    local text = hover(name, "maintenanceQuality")
                    check(text:find("ads_ws_tip_fluid_quality", 1, true), "quality label, bar and value explain measurement precision")
                    check(text:find("ads_ws_tip_" .. effect .. "_quality_effect", 1, true), "quality consequences match the fluid")
                    check(text:find("ads_ws_tip_fluid_reading_note", 1, true), "quality help explains the age of confirmed data")
                    check(not workshop.fluidConditionTooltipStatus1.visible, "colored state prefixes do not leak into metric help")
                end
            end
        end
    end
end
bindFluidHelp("motorOil", true, false)
fields.primaryAction.disabled = true
check(hover("primaryAction", "topUp"):find("ads_ws_tip_fluid_top_up", 1, true), "disabled top-up still explains the procedure")
fields.secondaryActionCartSurface:setVisible(true)
g_lastMousePosX, g_lastMousePosY = 0.645, 0.33
workshop:updateConsumableTooltip(500)
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "a compact remove-from-order cart does not show add-work help")
for _, page in ipairs({"maintenance", "overview"}) do
    for _, expanded in ipairs({false, true}) do
        local row = bindFluidHelp("battery", true, expanded, page)
        row.primaryActionKind, row.primaryId = "replaceConsumable", "tooltip_battery"
        fields.secondaryAction:setVisible(false)
        fields.secondaryActionSurface:setVisible(false)
        local action = hover("primaryAction", "replaceBattery")
        check(action:find("ads_ws_tip_battery_replace", 1, true), "battery replacement explains stock condition and charge")
        if expanded then
            check(hover("primaryActionSurface", "replaceBattery") == action, "battery card and button share help")
            for _, group in ipairs({{"metricOne", "maintenanceBatteryCondition", "condition"}, {"metricTwo", "maintenanceBatteryCharge", "charge"}}) do
                for _, suffix in ipairs({"Label", "BarTrack", "Value"}) do
                    local text = hover(group[1] .. suffix, group[2])
                    check(text:find("ads_ws_tip_battery_" .. group[3], 1, true), "battery bars explain the correct parameter")
                    check(text:find("ads_ws_tip_battery_measurement", 1, true), "battery readings explain precision and freshness")
                    check(not workshop.fluidConditionTooltipStatus1.visible, "status prefixes do not leak into battery bar help")
                end
            end
        end
    end
end
tooltipQuote = {allowed = false, reason = "playerPartRequired", blockedByWorkshop = true}
check(hover("primaryAction", "replaceBattery", true):find("ads_ws_tip_block_parts", 1, true), "battery replacement retains the orange shortage explanation")
tooltipQuote = {allowed = true}
for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication", "ptoLubrication"}) do
    for _, page in ipairs({"maintenance", "overview"}) do
        for _, expanded in ipairs({false, true}) do
            local row = bindFluidHelp(key, true, expanded, page)
            row.primaryActionKind, row.primaryId = "lubricate", "tooltip_grease"
            fields.secondaryAction:setVisible(false)
            fields.secondaryActionSurface:setVisible(false)
            local action = hover("primaryAction", "lubricate")
            check(action:find("ads_ws_tip_grease_action", 1, true), "grease action explains replenishment and its wear limits")
            check(action:find("ads_ws_tip_grease_selection", 1, true), "grease action explains recommended default and own-stock choice")
            if expanded then
                check(hover("primaryActionSurface", "lubricate") == action, "grease card and compact button share one description")
                for _, field in ipairs({"metricOneLabel", "metricOneBarTrack", "metricOneValue"}) do
                    check(hover(field, "maintenanceGreaseLevel"):find("ads_ws_tip_grease_level", 1, true), "grease label, bar and percentage explain supply")
                end
            end
        end
    end
end
tooltipGreaseItem.disabled = true
check(hover("primaryAction", "lubricate", true):find("ads_ws_tip_block_inspection", 1, true),
    "unknown grease supply accepts the shared visual or standard inspection")
tooltipGreaseItem.disabled = nil
tooltipQuote = {allowed = false, reason = "lubricationAlreadyFull"}
check(hover("primaryAction", "lubricate", true):find("ads_ws_tip_block_grease", 1, true), "full grease supply retains the shared orange refusal")
tooltipQuote = {allowed = true}

do
    local chainItem = registerTooltipItem({id = "tooltip_chain", procedureType = "lubricate", targetId = "implementChainLubrication"})
    for _, page in ipairs({"maintenance", "overview"}) do
        local row = bindFluidHelp("implementChainLubrication", true, true, page)
        row.primaryActionKind, row.primaryId = "lubricate", chainItem.id
        fields.secondaryAction:setVisible(false)
        fields.secondaryActionSurface:setVisible(false)
        local action = hover("primaryAction", "lubricate")
        check(action:find("ads_chain_oil_service", 1, true), "chain service explains the effect of oiling")
        check(action:find("ads_inspection_tip_implementChainLubrication_info", 1, true), "chain service explains oil consumption")
        check(not action:find("ads_ws_tip_grease_selection", 1, true), "chain service omits grease selection")
        check(hover("primaryActionSurface", "lubricate") == action, "chain card and button share help")
        check(hover("metricOneLabel", "maintenanceGreaseLevel"):find("ads_chain_oil_level", 1, true),
            "chain bar explains the remaining oil")
    end
end

for _, definition in ipairs({{"airFilter", true}, {"oilFilter", true}, {"fuelFilter", true},
    {"transmissionHydraulicOilFilter", true}, {"transmissionHydraulicOilFilter", false}}) do
    for _, page in ipairs({"maintenance", "overview"}) do
        for _, expanded in ipairs({false, true}) do
            local row = bindFluidHelp(definition[1], definition[2], expanded, page)
            row.primaryActionKind, row.primaryId = "replaceConsumable", "tooltip_filter"
            fields.secondaryAction:setVisible(false)
            fields.secondaryActionSurface:setVisible(false)
            local text = hover("primaryAction", "replaceFilter")
            check(text:find("ads_ws_tip_filter_replace", 1, true), "filter replacement explains its result")
            check((text:find("ads_ws_tip_filter_replace_used_air", 1, true) ~= nil) == (definition[1] == "airFilter"),
                "only air filters explain their used-filter counter rule")
            if expanded then
                check(hover("primaryActionSurface", "replaceFilter") == text, "the filter card and its button share help")
                for _, field in ipairs({"metricOneLabel", "metricOneBarTrack", "metricOneValue"}) do
                    local condition = hover(field, "maintenanceFilterCondition")
                    check(condition:find("ads_ws_tip_filter_condition", 1, true), "filter condition explains the inverse contamination scale")
                    check(condition:find("ads_ws_tip_fluid_reading_note", 1, true), "filter condition includes confirmed data freshness")
                end
            end
        end
    end
end

-- Warning text is queried from the actual quote and refreshed at the hover
-- delay, without rebuilding the row or repeatedly measuring the body.
bindFluidHelp("motorOil", true, true)
for _, case in ipairs({{"fluidTopUpNotRequired", "fluid"}, {"lubricationAlreadyFull", "grease"},
    {"stockMaterialMissing", "materials"}, {"playerPartRequired", "parts"}, {"playerPartQualityMismatch", "parts"},
    {"workshopToolMissing", "tools"}, {"workshopEquipmentInsufficient", "tools"},
    {"workshopConsumableNotOffered", "workshop"}, {"ownNeedsStaff", "staff"},
    {"contractNotAuthorized", "contract"}}) do
    tooltipQuote = {allowed = false, reason = case[1], blockedByWorkshop = true}
    local text = hover("primaryAction", "topUp", true)
    check(text:find("ads_ws_tip_block_" .. case[2], 1, true), "every refusal includes the matching corrective action")
    local last
    for index = 1, 24 do if workshop["fluidConditionTooltipLine" .. index].visible then last = workshop["fluidConditionTooltipLine" .. index] end end
    check(last.textColor[1] == ADS_Utils.COLOR_ORANGE[1] and last.textColor[2] == ADS_Utils.COLOR_ORANGE[2], "refusal is orange at the bottom")
end
tooltipQuote = {allowed = false, reason = "workshopConsumableNotOffered", blockedByWorkshop = true}
ADS_PlayerWorkshop.isSelfService = function() return true end
check(hover("primaryAction", "topUp", true):find("ads_ws_tip_block_self", 1, true), "self-service gets direct manual instructions")
ADS_PlayerWorkshop.isSelfService = function() return false end
tooltipQuote = {allowed = false, reason = "stockMaterialMissing", blockedByWorkshop = true}
hover("primaryAction", "topUp", true)
tooltipQuote = {allowed = true}
workshop:updateConsumableTooltip(500)
check(workshop.fluidConditionTooltipBox.visible and not popupText():find("ads_ws_tip_block_", 1, true),
    "supplying materials removes the warning while the same popup remains open")
tooltipQuote = {allowed = false, reason = "contractNotAuthorized", blockedByWorkshop = true}
workshop:updateConsumableTooltip(500)
check(popupText():find("ads_ws_tip_block_contract", 1, true), "a new refusal appears without moving the mouse")
tooltipQuote = {allowed = true}
ADS_Main = {isWorkshopTypeOpen = function() return false end}
check(hover("primaryAction", "topUp", true):find("ads_ws_tip_block_closed", 1, true), "closed workshop explains how to proceed")
tooltipQuote = {allowed = false, reason = "contractNotAuthorized", blockedByWorkshop = true}
check(not hover("primaryAction", "topUp", true):find("ads_ws_tip_block_closed", 1, true), "the real procedure refusal outranks scheduling")
ADS_Main = nil
tooltipQuote = {allowed = true}
workshop.vehicle.getWorkOrder = function() return {status = "running"} end
check(hover("primaryAction", "topUp", true):find("ads_ws_tip_block_busy", 1, true), "an existing order explains waiting")
workshop.vehicle.getWorkOrder = nil
tooltipTopUpItem.disabled = true
check(hover("primaryAction", "topUp", true):find("ads_ws_tip_block_inspection", 1, true), "missing confirmed data explains which inspection to perform")
tooltipTopUpItem.disabled = nil
setTooltipExclusiveActions({"tooltip_topUp", "tooltip_replace"})
workshop.orderSelection.tooltip_topUp = true
check(hover("secondaryAction", "replaceFluid", true):find("ads_ws_tip_block_exclusive", 1, true), "mutually exclusive work explains removal from the order")
workshop.orderSelection = {}

registerTooltipItem({id = "tooltip_repair", procedureType = "repairComponent", targetId = "radiator"})
registerTooltipItem({id = "tooltip_component_replace", procedureType = "replaceComponent", targetId = "radiator"})
local tooltipQuickFixItem = registerTooltipItem({id = "tooltip_quick_fix", procedureType = "quickFixComponent", targetId = "radiator"})
fields.tertiaryAction, fields.tertiaryActionSurface = element(0.86, 0.10), element(0.85, 0.12)
fields.tertiaryAction.absPosition[2], fields.tertiaryActionSurface.absPosition[2] = 0.32, 0.3
fields.tertiaryActionSurface.absSize[2] = 0.18
fields.tertiaryActionCartSurface = element(0.86, 0.10)
fields.tertiaryActionCartSurface:setVisible(false)
fields.warrantyBadge, fields.warrantyBadgeText = element(0.23, 0.04), element(0.23, 0.04)
fields.warrantyDenialDescription = element(0.01, 0.31)
fields.warrantyDenialDescription.absPosition[2] = 0.58
fields.warrantyDenialDescription:setVisible(false)
for index, name in ipairs({"metricThreeLabel", "metricThreeBarTrack", "metricThreeValue"}) do
    fields[name] = element(({0.01, 0.12, 0.29})[index], 0.08)
    fields[name].absPosition[2] = 0.5
    fields[name]:setVisible(false)
end
local componentRow = {name = "Radiator", icon = "radiator.dds", expansionKey = "component:radiator", componentId = "radiator",
    status = "No action required", statusIcon = "workshop_status_normal.dds",
    primaryId = "tooltip_repair", primaryActionKind = "repair",
    secondaryId = "tooltip_component_replace", secondaryActionKind = "replaceComponent",
    tertiaryId = "tooltip_quick_fix", tertiaryActionKind = "quickFix"}
workshop.repairList = element(0, 0.9)
workshop.repairList.absSize[2] = 0.7
workshop.repairList.getElementAtScreenPosition = function() return hoveredCell end
workshop.repairSections = {{items = {componentRow}}}
workshop.activePage = "repair"
workshop.activeTooltipRow = componentRow
workshop.expandedServiceRows = {[componentRow.expansionKey] = true}
workshop:populateCellForItemInSection(workshop.repairList, 1, 1, cell)
tooltipQuote = {allowed = false, reason = "componentAlreadyRepaired"}
check(hover("primaryAction", "repair", true):find("ads_ws_tip_block_component_no_repair", 1, true), "unnecessary repairs explain diagnostics as the next step")
tooltipQuote = {allowed = true}

for _, page in ipairs({"repair", "overview"}) do
    local list = page == "repair" and workshop.repairList or workshop.overviewList
    if page == "overview" then workshop.overviewSections = {{items = {componentRow}}} end
    for _, expanded in ipairs({false, true}) do
        workshop.activePage = page
        workshop.expandedServiceRows[componentRow.expansionKey] = expanded
        workshop:populateCellForItemInSection(list, 1, 1, cell)
        local componentHelp
        for _, field in ipairs({"partIcon", "partName"}) do
            local text = hover(field, "componentInfo", true)
            check(componentHelp == nil or componentHelp == text, "component name and icon share approved purpose help")
            componentHelp = text
            local previous = 0
            for _, suffix in ipairs({"purpose", "life", "activity", "passive", "factors", "wear", "failure", "service"}) do
                local position = text:find("ads_ws_tip_component_radiator_" .. suffix, 1, true)
                check(position ~= nil and position > previous, "radiator purpose, life, activity and consequences follow the agreed order")
                previous = position
            end
            check(text:find("ads_ws_tip_component_life_warning", 1, true) > previous, "nominal life ends with its caution")
            local last
            local boldHours = false
            for index = 1, workshop.fluidConditionTooltipLineCount do
                local line = workshop["fluidConditionTooltipLine" .. index]
                if line.visible then
                    last = line
                    boldHours = boldHours or line.textBold and line.text:find("100 active hours", 1, true) ~= nil
                end
            end
            for index = 1, inlineCount do
                local fragment = workshop["fluidConditionTooltipInline" .. index]
                boldHours = boldHours or fragment.visible and fragment.textBold and fragment.text:find("100 active hours", 1, true) ~= nil
            end
            check(boldHours, "the calculated nominal hours are bold")
            for channel = 1, 4 do check(last.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel], "nominal-life caution is orange") end
        end
        for _, parameter in ipairs({
            {"metricOne", "componentResource", "resource"},
            {"metricTwo", "componentEfficiency", "efficiency"},
            {"metricThree", "componentStress", "stress"}
        }) do
            local previous
            for _, suffix in ipairs({"Label", "BarTrack", "Value"}) do
                local field = parameter[1] .. suffix
                fields[field]:setVisible(expanded)
                if expanded then
                    local text = hover(field, parameter[2])
                    check(previous == nil or previous == text, "component metric label, bar and value share the same help")
                    previous = text
                    local body = text:find("ads_ws_tip_component_" .. parameter[3], 1, true)
                    local depth = text:find("ads_ws_tip_component_measurement_depth", 1, true)
                    local confirmation = text:find("ads_ws_tip_component_measurement_confirmation", 1, true)
                    check(body ~= nil and depth > body and confirmation > depth,
                        "component help explains the parameter before inspection depth and confirmed-data rules")
                    check(not text:find("ads_ws_tip_fluid_reading_note", 1, true), "component measurements do not inherit fluid help")
                    check((text:find("ads_ws_tip_component_stress_no_recovery", 1, true) ~= nil) == (parameter[2] == "componentStress"),
                        "only the stress parameter explains disabled passive recovery")
                    for index = 1, 8 do
                        local label = workshop["fluidConditionTooltipStatus" .. index]
                        check(label == nil or not label.visible, "component readings do not retain colored legend labels")
                    end
                end
            end
        end
        local stateHelp
        for _, field in ipairs({"statusIcon", "partStatus"}) do
            local text = hover(field, "componentStates")
            check(stateHelp == nil or text == stateHelp, "component icon and status text share one description")
            stateHelp = text
            local previous = text:find("ads_ws_tip_component_states_intro", 1, true)
            check(previous ~= nil, "component state help explains confirmed data and inspection depth first")
            for index, status in ipairs({
                {"noVisibleDefects", "no_visible_defects", {0.455, 0.565, 0.115, 1}},
                {"normal", "normal", {0.455, 0.565, 0.115, 1}},
                {"attention", "attention", {0.95, 0.78, 0.02, 1}},
                {"preventiveRepair", "preventive_repair", {1, 0.52, 0.02, 1}},
                {"replacement", "replacement", {1, 0.52, 0.02, 1}},
                {"fault", "fault", {0.9, 0.16, 0.12, 1}},
                {"defect", "defect", {0.9, 0.16, 0.12, 1}},
                {"notInspected", "not_inspected", {0.65, 0.65, 0.65, 1}}
            }) do
                local position = text:find("ads_ws_tip_component_state_" .. status[1], 1, true)
                check(position ~= nil and position > previous, "all component statuses are grouped in palette order")
                previous = position
                local label = workshop["fluidConditionTooltipStatus" .. index]
                check(label.visible and label.text == g_i18n:getText("ads_ws_component_status_" .. status[2]),
                    "each status uses the same label as the row")
                for channel = 1, 4 do
                    check(label.textColor[channel] == status[3][channel], "component status colors match the workshop palette")
                end
            end
            check(not text:find("ads_ws_tip_fluid_states_intro", 1, true), "component statuses do not inherit fluid meanings")
        end
        for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
            local text = hover(field, "componentTiers")
            local previous = text:find("ads_ws_tip_component_tiers_intro", 1, true)
            check(previous ~= nil, "component grade help starts with the parameter explanation")
            for index, tier in ipairs({"USED", "AFTERMARKET", "OEM", "PREMIUM"}) do
                local position = text:find("ads_ws_tip_component_tier_" .. tier:lower(), 1, true)
                check(position ~= nil and position > previous, "all four component classes follow the introduction in order")
                previous = position
                local label = workshop["fluidConditionTooltipStatus" .. index]
                check(label.visible and label.text == g_i18n:getText("ads_spec_part_types_" .. tier:lower()),
                    "component type uses its existing localized name")
                for channel = 1, 4 do
                    check(label.textColor[channel] == componentTierColors[tier][channel], "component type uses its badge color")
                end
            end
            check(not workshop.fluidConditionTooltipStatus5.visible and not workshop.fluidConditionTooltipStatus6.visible,
                "component classes clear unused status labels")
            check(not workshop.fluidConditionTooltipStatus7.visible and not workshop.fluidConditionTooltipStatus8.visible,
                "extra component state labels are hidden when showing classes")
            check(not text:find("ads_inspection_tip_intro_tiers", 1, true), "component help does not show the fluid mixing rules")
        end
        for _, prefix in ipairs({"primary", "secondary", "tertiary"}) do
            fields[prefix .. "ActionSurface"]:setVisible(expanded)
            local kind = prefix == "primary" and "repair" or prefix == "secondary" and "replaceComponent" or "quickFix"
            local key = prefix == "primary" and "ads_ws_tip_component_repair"
                or prefix == "secondary" and "ads_ws_tip_component_replace" or "ads_ws_tip_component_quick_fix"
            local text = hover(prefix .. "Action", kind, true)
            check(text:find(key, 1, true), "component actions explain the agreed repair or replacement behavior")
            check(text:find("ads_ws_tip_component_action_note", 1, true), "component work explains adding to the order")
            check(not text:find("ads_ws_tip_fluid_action_note", 1, true), "labor-only repair does not demand fluid materials")
            if expanded then
                check(hover(prefix .. "ActionSurface", kind) == text, "component card and button share the same help")
            end
        end
        for _, case in ipairs({
            {"repair", "primary", "repairNotAllowed", "componentNotRepairable", "not_repairable"},
            {"repair", "primary", "repairNotAllowed", "componentTooWorn", "worn"},
            {"repair", "primary", "repairNotAllowed", "componentTerminalDamage", "terminal"},
            {"repair", "primary", "componentAlreadyRepaired", nil, "no_repair"},
            {"replaceComponent", "secondary", "usedPartNotAllowed", nil, "no_used"},
            {"quickFix", "tertiary", "quickFixNoFault", nil, "no_fault"},
            {"quickFix", "tertiary", "quickFixNotAllowed", nil, "not_allowed"},
            {"quickFix", "tertiary", "quickFixNotAllowed", "quickFixTerminalDamage", "terminal"},
            {"quickFix", "tertiary", "quickFixAlreadyApplied", nil, "used"}
        }) do
            tooltipQuote = {allowed = false, reason = case[3], reasonArgs = {repairRestriction = case[4], quickFixRestriction = case[4]}}
            local text = hover(case[2] .. "Action", case[1], true)
            local warningPrefix = case[1] == "quickFix" and "ads_ws_tip_block_quick_fix_" or "ads_ws_tip_block_component_"
            check(text:find(warningPrefix .. case[5], 1, true), "component refusal names the exact restriction and next step")
            check(not text:find("ads_ws_tip_block_unavailable", 1, true), "specific component reasons do not become generic warnings")
            local last
            for index = 1, 24 do
                if workshop["fluidConditionTooltipLine" .. index].visible then
                    last = workshop["fluidConditionTooltipLine" .. index]
                end
            end
            for channel = 1, 4 do
                check(last.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel], "component refusal is orange")
            end
            if expanded then
                check(hover(case[2] .. "ActionSurface", case[1], true) == text, "component refusal covers the whole action card")
            end
            tooltipQuote = {allowed = true}
            workshop:updateConsumableTooltip(500)
            check(not popupText():find(warningPrefix, 1, true), "resolved component restrictions disappear without moving the pointer")
        end
        local warrantyHelp
        for _, field in ipairs({"warrantyBadge", "warrantyBadgeText"}) do
            local text = hover(field, "componentWarranty")
            check(warrantyHelp == nil or text == warrantyHelp, "warranty chip and text share one explanation")
            warrantyHelp = text
            local coverage = text:find("ads_ws_tip_component_warranty", 1, true)
            local scope = text:find("ads_ws_tip_component_warranty_scope", 1, true)
            local term = text:find("ads_ws_tip_component_warranty_term", 1, true)
            check(coverage ~= nil and scope > coverage and term > scope, "warranty explains coverage, exclusions and both expiration limits")
            check(not text:find("ads_ws_tip_component_warranty_denied", 1, true), "active coverage without a refusal does not show denial instructions")
        end
        componentRow.warrantyDenialDescription = "Denied claim"
        workshop:updateConsumableTooltip(500)
        check(popupText():find("ads_ws_tip_component_warranty_denied", 1, true), "a newly denied claim refreshes an open warranty tooltip")
        fields.warrantyDenialDescription:setVisible(true)
        local denied = hover("warrantyDenialDescription", "componentWarranty", true)
        check(denied:find("ads_ws_tip_component_warranty_denied", 1, true), "the visible claim refusal explains its scope and next step")
        local last = workshop["fluidConditionTooltipLine" .. workshop.fluidConditionTooltipLineCount]
        for index = workshop.fluidConditionTooltipLineCount, 1, -1 do
            if workshop["fluidConditionTooltipLine" .. index].visible then last = workshop["fluidConditionTooltipLine" .. index]; break end
        end
        for channel = 1, 4 do check(last.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel], "warranty denial is orange") end
        componentRow.warrantyDenialDescription = nil
        workshop:updateConsumableTooltip(500)
        check(not popupText():find("ads_ws_tip_component_warranty_denied", 1, true), "clearing a claim refusal removes its orange text")
        fields.warrantyDenialDescription:setVisible(false)
    end
end

tooltipQuickFixItem.disabled = true
check(hover("tertiaryAction", "quickFix", true):find("ads_ws_tip_block_quick_fix_no_fault", 1, true),
    "an unconfirmed quick-fix target asks for inspection even when the live quote is allowed")
tooltipQuickFixItem.disabled = nil

local originalStressRecovery = ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE
local originalNominalLife, originalPassiveWear = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED
for _, component in ipairs({
    {id = "coolantPump", name = "Coolant pump", hours = 85, scaledHours = 340, passive = true},
    {id = "thermostat", name = "Thermostat", hours = 90, scaledHours = 360, passive = false},
    {id = "coolingFanDrive", name = "Cooling fan drive", hours = 90, scaledHours = 360, passive = true},
    {id = "alternator", name = "Alternator", hours = 90, scaledHours = 360, passive = true},
    {id = "starterMotor", name = "Starter", cycles = 300, scaledCycles = 600, passive = true},
    {id = "engineControlUnit", name = "Engine control unit", hours = 115, scaledHours = 460, passive = true},
    {id = "engineWiringHarness", name = "Engine wiring harness", hours = 90, scaledHours = 360, passive = true},
    {id = "dryClutchPack", name = "Dry clutch pack", hours = 70, scaledHours = 280, passive = true},
    {id = "powershiftClutchPack", name = "Powershift clutch pack", hours = 95, scaledHours = 380, passive = false},
    {id = "torqueConverter", name = "Torque converter", hours = 105, scaledHours = 420, passive = false},
    {id = "cvtVariator", name = "CVT variator", hours = 90, scaledHours = 360, passive = false},
    {id = "manualGearSet", name = "Manual gearbox gears", hours = 115, scaledHours = 460, passive = false},
    {id = "powershiftGearSet", name = "Powershift gears", hours = 100, scaledHours = 400, passive = false},
    {id = "automaticGearSet", name = "Automatic gears", hours = 105, scaledHours = 420, passive = false},
    {id = "transmissionHydraulicControl", name = "Transmission hydraulic control", hours = 100, scaledHours = 400, passive = false},
    {id = "differentialFinalDrive", name = "Differential and final drive", hours = 115, scaledHours = 460, passive = true},
    {id = "finalReductionSet", name = "Final reductions", hours = 95, scaledHours = 380, passive = true},
    {id = "ptoClutch", name = "PTO clutch", hours = 75, scaledHours = 300, passive = false},
    {id = "ptoDriveShaft", name = "PTO drive shaft", hours = 75, scaledHours = 300, passive = true},
    {id = "brakeMechanisms", name = "Brake mechanisms", hours = 65, scaledHours = 260, passive = true},
    {id = "steeringMechanism", name = "Steering mechanism", hours = 85, scaledHours = 340, passive = true},
    {id = "frontDriveAxle", name = "Front driven axle", hours = 95, scaledHours = 380, passive = true},
    {id = "trackTensioner", name = "Track tensioners", hours = 100, scaledHours = 400, passive = true},
    {id = "harvestDrive", name = "Harvest drive", hours = 70, scaledHours = 280, passive = true},
    {id = "threshingSeparationUnit", name = "Threshing and separation unit", hours = 110, scaledHours = 440, passive = true},
    {id = "unloadingAuger", name = "Unloading auger", hours = 100, scaledHours = 400, passive = true},
    {id = "forageChoppingUnit", name = "Forage chopping unit", hours = 80, scaledHours = 320, passive = true},
    {id = "forageDischargeUnit", name = "Forage discharge unit", hours = 100, scaledHours = 400, passive = true},
    {id = "rootCropCleaningUnit", name = "Root crop cleaning unit", hours = 90, scaledHours = 360, passive = true, hopper = true},
    {id = "vegetableHarvestingUnit", name = "Vegetable harvesting unit", hours = 85, scaledHours = 340, passive = true, hopper = true},
    {id = "sugarcaneChoppingUnit", name = "Sugarcane chopping unit", hours = 75, scaledHours = 300, passive = true, hopper = true},
    {id = "vineShakingUnit", name = "Vine shaking unit", hours = 100, scaledHours = 400, passive = true, hopper = true},
    {id = "cottonPickingUnit", name = "Cotton picking unit", hours = 90, scaledHours = 360, passive = true, hopper = true},
    {id = "hopperUnloadingMechanism", name = "Hopper unloading mechanism", hours = 120, scaledHours = 480, passive = true},
    {id = "unloadingConveyor", name = "Unloading conveyor", hours = 100, scaledHours = 400, passive = true},
    {id = "cottonModuleHandlingUnit", name = "Cotton module handling unit", hours = 110, scaledHours = 440, passive = true},
    {id = "cylinderPistonCranktrain", name = "Cylinder-piston and cranktrain assembly", hours = 120, scaledHours = 480, passive = false},
    {id = "cylinderHeadValveTrain", name = "Cylinder head and valve train", hours = 115, scaledHours = 460, passive = true},
    {id = "turbocharger", name = "Turbocharger", hours = 90, scaledHours = 360, passive = true},
    {id = "engineOilPump", name = "Engine oil pump", hours = 105, scaledHours = 420, passive = false},
    {id = "highPressureFuelPump", name = "High-pressure fuel pump", hours = 95, scaledHours = 380, passive = false},
    {id = "injectorSet", name = "Injector set", hours = 85, scaledHours = 340, passive = true},
    {id = "plowShares", name = "Plow shares & moldboards", hours = 30, scaledHours = 120, passive = true},
    {id = "subsoilerShanks", name = "Subsoiler shanks & points", hours = 40, scaledHours = 160, passive = true},
    {id = "cultivatorTines", name = "Cultivator tines & sweeps", hours = 35, scaledHours = 140, passive = true},
    {id = "harrowDiscs", name = "Harrow discs", hours = 50, scaledHours = 200, passive = true},
    {id = "rollerDrums", name = "Roller drums & rings", hours = 80, scaledHours = 320, passive = true},
    {id = "implementToolBearings", name = "Working tool bearings", hours = 65, scaledHours = 260, passive = true},
    {id = "implementHydraulicCylinders", name = "Hydraulic cylinders", hours = 60, scaledHours = 240, passive = true},
    {id = "implementHydraulicHoses", name = "Hydraulic hoses & lines", hours = 55, scaledHours = 220, passive = true},
    {id = "implementFrame", name = "Implement frame & hitch", hours = 300, scaledHours = 1200, passive = true},
    {id = "implementRunningGear", name = "Running gear & axles", hours = 130, scaledHours = 520, passive = false},
    {id = "headerDrive", name = "Header drive", hours = 52, scaledHours = 208, passive = true},
    {id = "headerKnife", name = "Knife", hours = 22, scaledHours = 88, passive = true},
    {id = "headerCorn", name = "Corn rollers", hours = 32, scaledHours = 128, passive = true},
    {id = "headerDiscs", name = "Cutting discs", hours = 30, scaledHours = 120, passive = true},
    {id = "headerBar", name = "Cutter bar", hours = 36, scaledHours = 144, passive = true},
    {id = "headerSaws", name = "Saws", hours = 29, scaledHours = 116, passive = true},
    {id = "headerPickup", name = "Pickup", hours = 31, scaledHours = 124, passive = true},
    {id = "headerFeed", name = "Header feed", hours = 40, scaledHours = 160, passive = true}
}) do
    local infoRow = {}
    for key, value in pairs(componentRow) do infoRow[key] = value end
    infoRow.componentId, infoRow.name = component.id, component.name
    infoRow.icon, infoRow.expansionKey = component.id .. ".dds", "component:" .. component.id
    local prefix = "ads_ws_tip_component_" .. component.id .. "_"
    for _, page in ipairs({"repair", "overview"}) do
        local list = page == "repair" and workshop.repairList or workshop.overviewList
        workshop.activePage, workshop.activeTooltipRow = page, infoRow
        if page == "repair" then workshop.repairSections = {{items = {infoRow}}}
        else workshop.overviewSections = {{items = {infoRow}}} end
        for _, expanded in ipairs({false, true}) do
            workshop.expandedServiceRows = {[infoRow.expansionKey] = expanded}
            workshop:populateCellForItemInSection(list, 1, 1, cell)
            local previousHelp
            for _, field in ipairs({"partIcon", "partName"}) do
                local text = hover(field, "componentInfo", true)
                check(previousHelp == nil or text == previousHelp, "component name and icon share one purpose tooltip")
                previousHelp = text
                local previous = 0
                for _, suffix in ipairs({"purpose", "life", "activity", component.passive and "passive" or "no_passive", "factors", "wear", "failure", "service"}) do
                    local position = text:find(prefix .. suffix, 1, true)
                    check(position ~= nil and position > previous, "component help keeps all approved sections in order")
                    previous = position
                end
                local lifeText = tostring(component.cycles or component.hours) .. (component.cycles and " attempts" or " active hours")
                check(text:find(lifeText, 1, true), "component life uses its individual nominal-life factor and resource unit")
                check(not text:find("ads_ws_tip_component_radiator_", 1, true), "recycled component rows do not retain radiator descriptions")
                if not component.passive then
                    check(not text:find(prefix .. "passive", 1, true), "a part without passive wear does not claim outdoor aging")
                end
            end
            if component.id == "implementHydraulicCylinders" or component.id == "implementFrame" then
                local previousMowers = ADS_Mowers
                ADS_Mowers = {getProfile = function(vehicle) return vehicle == workshop.vehicle and {} or nil end}
                local text = hover("partName", "componentInfo", true)
                check(text:find(prefix .. "header_factors", 1, true) and text:find(prefix .. "purpose", 1, true),
                    "mower shares header wear factors and keeps implement purpose")
                if component.id == "implementFrame" then
                    check(text:find(prefix .. "mower_activity", 1, true) and text:find(prefix .. "mower_failure", 1, true)
                        and text:find(prefix .. "header_service", 1, true), "mower frame explains transport and crack growth")
                else
                    check(text:find(prefix .. "header_activity", 1, true), "mower lift explains rod motion")
                end
                ADS_Mowers = previousMowers
                text = hover("partName", "componentInfo", true)
                check(text:find(prefix .. "factors", 1, true) and text:find(prefix .. "failure", 1, true),
                    "other implements retain their wear factors and failure help")
            end
            if component.id == "transmissionHydraulicControl" then
                workshop.vehicle.testCvt = true
                for _, field in ipairs({"partIcon", "partName"}) do
                    local text = hover(field, "componentInfo", true)
                    check(text:find(prefix .. "wear_cvt", 1, true) and text:find(prefix .. "failure_cvt", 1, true),
                        "CVT hydraulic-control help follows the core transmission applicability rule")
                end
                workshop.vehicle.testCvt = false
                local text = hover("partName", "componentInfo", true)
                check(not text:find(prefix .. "wear_cvt", 1, true) and not text:find(prefix .. "failure_cvt", 1, true),
                    "recycled hydraulic-control rows do not retain the CVT description")
            end
            if component.hopper then
                workshop.vehicle.testFiniteHopper = true
                for _, field in ipairs({"partIcon", "partName"}) do
                    local text = hover(field, "componentInfo", true)
                    check(text:find(prefix .. "wear_hopper", 1, true) and text:find(prefix .. "failure_hopper", 1, true),
                        "crop-loss help follows the same finite-hopper applicability rule as the yield effects")
                end
                workshop.vehicle.testFiniteHopper = false
                local text = hover("partName", "componentInfo", true)
                check(not text:find(prefix .. "wear_hopper", 1, true) and not text:find(prefix .. "failure_hopper", 1, true),
                    "a machine without a finite hopper does not retain crop-loss explanations")
            end
            if component.id == "unloadingConveyor" then
                workshop.vehicle.testDirectConveyor = true
                for _, field in ipairs({"partIcon", "partName"}) do
                    local text = hover(field, "componentInfo", true)
                    for _, suffix in ipairs({"activity", "wear", "failure"}) do
                        check(text:find(prefix .. suffix .. "_direct", 1, true),
                            "direct-discharge conveyors describe work-drive activity and harvesting limits")
                    end
                end
                workshop.vehicle.testDirectConveyor = false
                local text = hover("partName", "componentInfo", true)
                for _, suffix in ipairs({"activity", "wear", "failure"}) do
                    check(not text:find(prefix .. suffix .. "_direct", 1, true),
                        "recycled hopper conveyors do not retain direct-discharge explanations")
                end
            end
            ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED = false
            check(hover("partIcon", "componentInfo", true):find(prefix .. "no_passive", 1, true),
                "component passive wear explanation follows current settings")
            ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED = originalPassiveWear
        end
    end
    ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 200
    displayScale = 2
    local scaledLifeText = tostring(component.scaledCycles or component.scaledHours) .. (component.cycles and " attempts" or " active hours")
    check(hover("partName", "componentInfo", true):find(scaledLifeText, 1, true),
        "component life follows lifespan settings; only hours follow clock display scaling")
    ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = originalNominalLife
    displayScale = 1
end
workshop.overviewSections = {{items = {componentRow}}}
workshop.activePage, workshop.activeTooltipRow = "overview", componentRow
workshop.expandedServiceRows = {[componentRow.expansionKey] = true}
workshop:populateCellForItemInSection(workshop.overviewList, 1, 1, cell)
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 180
displayScale = 2
check(hover("partName", "componentInfo", true):find("360 active hours", 1, true), "nominal life follows settings and the display clock")
ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED = false
local noPassiveHelp = hover("partIcon", "componentInfo", true)
check(noPassiveHelp:find("ads_ws_tip_component_radiator_no_passive", 1, true), "disabled passive wear is explained")
check(not noPassiveHelp:find("ads_ws_tip_component_radiator_passive", 1, true), "disabled passive wear does not promise outdoor aging")
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED = originalNominalLife, originalPassiveWear
displayScale = 1
ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE = 1
check(not hover("metricThreeBarTrack", "componentStress"):find("ads_ws_tip_component_stress_no_recovery", 1, true),
    "enabling passive recovery removes the no-recovery statement")
ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE = originalStressRecovery
check(hover("metricThreeValue", "componentStress"):find("ads_ws_tip_component_stress_no_recovery", 1, true),
    "current settings determine the passive recovery explanation")

local defaultGetText = g_i18n.getText
g_i18n.getText = function(self, key)
    if key == "ads_ws_tip_component_radiator_factors" then
        return string.rep("plain [b]bold[/b] ", 14) .. "last-fragment"
    end
    return defaultGetText(self, key)
end
local styledHelp = hover("partName", "componentInfo", true)
check(workshop.fluidConditionTooltipInlineCount > inlineCount, "headings and emphasis can exceed the original inline slots")
check(styledHelp:find("last-fragment", 1, true), "long styled component text is not truncated")
g_i18n.getText = defaultGetText
hover("metricThreeBarTrack", "componentStress")
for index = 1, workshop.fluidConditionTooltipInlineCount do
    check(not workshop["fluidConditionTooltipInline" .. index].visible,
        "all retained heading and emphasis fragments are hidden on an unstyled tooltip")
end

g_i18n.getText = function(self, key)
    if key == "ads_ws_tip_component_states_intro" then return defaultGetText(self, key) .. " " .. string.rep("confirmed ", 180) end
    return defaultGetText(self, key)
end
local longHelp = hover("partStatus", "componentStates")
check(workshop.fluidConditionTooltipLineCount > 24, "long translations can exceed the saved text slots")
check(longHelp:find("ads_ws_tip_component_state_notInspected", 1, true), "the final status is not truncated in a long translation")
g_i18n.getText = defaultGetText
hover("tierBadge", "componentTiers")
for index = 25, workshop.fluidConditionTooltipLineCount do
    check(not workshop["fluidConditionTooltipLine" .. index].visible, "extra text lines are hidden when returning to shorter help")
end

registerTooltipItem({id = "tooltip_additional", name = "Additional job", procedureType = "additionalWork"})
local additionalRow = {cards = {{itemId = "tooltip_additional", titleKey = "ads_ws_detail_repair",
    descriptionKey = "ads_ws_detail_repair_description", description = "Repair"}}}
workshop.additionalWorksList = element(0, 0.9)
workshop.additionalWorksList.absSize[2] = 0.7
workshop.additionalWorksList.getElementAtScreenPosition = function() return hoveredCell end
workshop.additionalWorkSections = {{items = {additionalRow}}}
workshop.activePage, workshop.activeTooltipRow = "additionalWorks", additionalRow
workshop:populateCellForItemInSection(workshop.additionalWorksList, 1, 1, cell)
fields.card1 = element(0.4, 0.18)
fields.card1.absPosition[2] = 0.32
tooltipQuote = {allowed = false, reason = "workshopFeatureMissing", blockedByWorkshop = true}
check(hover("card1", "additional", true):find("ads_ws_tip_block_workshop", 1, true), "additional-work cards also explain their actual refusal")
tooltipQuote = {allowed = true}

for _, name in ipairs(fluidHelpFields) do fields[name]:setVisible(false) end
fields.primaryAction:setVisible(false)
fields.secondaryAction:setVisible(false)

bindWorkshop("motorOil", true, false)
hover("partStatus")
workshop.workInProgress = true
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "masked fluid readings do not show an old status tooltip")
workshop.workInProgress = false
hover("partName")
bindWorkshop("coolant", true, true)
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "recycled maintenance row clears the old popup")
workshop:updateConsumableTooltip(500)
check(popupText():find("ads_inspection_tip_coolant_info", 1, true), "recycled expanded row explains its new consumable")
workshop.activePage = "manage"
workshop:updateConsumableTooltip(16)
check(not workshop.fluidConditionTooltipBox.visible, "leaving prepared procedure pages hides consumable help")
bindWorkshop("battery", true, false)
hover("partName")
workshop:populateCellForItemInSection(workshop.orderList, 1, 1, cell)
check(cell.adsFluidTooltipRow == nil and cell.adsFluidTooltipType == nil, "reusing a cell outside Maintenance clears hover metadata")
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "a cleared maintenance cell cannot open stale help")

bindWorkshop("airFilter", true, true, "overview")
local maintenanceGetter = workshop.maintenanceList.getElementAtScreenPosition
workshop.maintenanceList.getElementAtScreenPosition = function() error("Overview must not read a hidden Maintenance list") end
check(hover("partStatus"):find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "Overview uses only its own visible list")
workshop.maintenanceList.getElementAtScreenPosition = maintenanceGetter
workshop.managementOnly = true
workshop:updateConsumableTooltip(16)
check(not workshop.fluidConditionTooltipBox.visible, "workshop management hides consumable help")
workshop.managementOnly = false
hover("partStatus")
workshop.overviewSections = {{items = {{name = "radiator", icon = "radiator.dds", expansionKey = "component:radiator"}}}}
workshop:populateCellForItemInSection(workshop.overviewList, 1, 1, cell)
check(cell.adsFluidTooltipRow == nil and cell.adsFluidTooltipType == nil, "an Overview component clears recycled consumable metadata")
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "Overview components never inherit filter help")

-- The fixed type plate reuses the styled renderer on every workshop page.
-- Load real English text so wrapping and all five independently colored names
-- are exercised together, including the current type and live badges.
do
    local textFile = assert(io.open("translations/l10n_en.xml", "r"))
    local localized = {}
    for key, value in textFile:read("*a"):gmatch('<text name="([^"]+)" text="([^"]*)"') do
        localized[key] = value:gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")
    end
    textFile:close()
    local originalGetText = g_i18n.getText
    g_i18n.getText = function(self, key) return localized[key] or originalGetText(self, key) end
    local definitions = {}
    for key, config in pairs(ADS_Config.MAINTENANCE.WORKSHOP.TYPES) do
        definitions[key] = {key = key, id = config.id, titleKey = config.titleKey, color = config.color}
        definitions[config.id] = definitions[key]
    end
    ADS_Workshop.getType = function(key) return definitions[key] end
    ADS_Workshop.BADGE_TONES = {POSITIVE = "positive", NOTICE = "notice", WARNING = "warning", CRITICAL = "critical"}
    local badges = {{text = "Current service details", tone = "warning"}}
    ADS_Workshop.collectBadges = function() return badges end
    utf8ToUpper = string.upper
    workshop.updateWorkshopEquipment = function() end
    workshop.workshopTypeIcon = element(0.91, 0.015)
    workshop.workshopTypeOverline = element(0.93, 0.015)
    workshop.workshopTypeText = element(0.95, 0.015)
    workshop.workshopTypeEditButton = element(0.97, 0.015)
    workshop.workshopTypeEditButton.setDisabled = function() end
    workshop.workshopSiteKey, workshop.workshopSiteEditable = "fixture", true
    local function fragments()
        local result = {}
        for _, group in ipairs({{"fluidConditionTooltipLine", workshop.fluidConditionTooltipLineCount or 24},
            {"fluidConditionTooltipInline", workshop.fluidConditionTooltipInlineCount or inlineCount}}) do
            for index = 1, group[2] do
                local fragment = workshop[group[1] .. index]
                if fragment ~= nil and fragment.visible then result[#result + 1] = fragment end
            end
        end
        table.sort(result, function(a, b)
            if a.position[2] ~= b.position[2] then return a.position[2] > b.position[2] end
            return a.position[1] < b.position[1]
        end)
        return result
    end
    local function readTypeHelp()
        local text = {}
        for _, fragment in ipairs(fragments()) do
            text[#text + 1] = fragment.text
            check(not fragment.text:find("[w=", 1, true) and not fragment.text:find("[/w]", 1, true),
                "workshop-name markup never reaches the GUI")
        end
        return table.concat(text, " ")
    end
    for _, key in ipairs({"DEALER", "MOBILE", "OWN", "OWN_MOBILE", "PLAYER"}) do
        workshop.workshopType = definitions[key].id
        workshop:setWorkshopTypePlate(workshop.workshopType)
        for _, page in ipairs({"maintenance", "repair", "overview", "additionalWorks", "manage"}) do
            workshop.activePage, workshop.managementOnly = page, page == "manage"
            local previous
            for _, target in ipairs({workshop.workshopTypeIcon, workshop.workshopTypeOverline,
                workshop.workshopTypeText, workshop.workshopTypeEditButton}) do
                ADS_ConsumableTooltip.hide(workshop)
                g_lastMousePosX, g_lastMousePosY = target.absPosition[1] + 0.005, target.absPosition[2] + 0.01
                workshop:updateConsumableTooltip(16)
                workshop:updateConsumableTooltip(499)
                check(not workshop.fluidConditionTooltipBox.visible, "type plate waits for the existing hover delay")
                workshop:updateConsumableTooltip(1)
                check(workshop.fluidConditionTooltipBox.visible, "type icon, both labels and pencil share rich help on every page")
                local text = readTypeHelp()
                check(previous == nil or previous == text, "every type-plate target has identical content")
                previous = text
                check(workshop.fluidConditionTooltipTitle.text == localized.ads_ws_workshop_type_overline,
                    "type help uses the common framed popup title")
                check(text:find("Current:", 1, true) and text:find(localized[definitions[key].titleKey], 1, true),
                    "type help identifies the current actual workshop type")
                check(text:find("Current service details", 1, true), "existing live badges remain in rich help")
                for _, typeKey in ipairs({"DEALER", "MOBILE", "OWN", "OWN_MOBILE", "PLAYER"}) do
                    local name, found = localized[definitions[typeKey].titleKey], false
                    for _, fragment in ipairs(fragments()) do
                        if fragment.text:match("^%s*(.-)%s*$") == name then
                            found = true
                            for channel = 1, 4 do
                                check(fragment.textColor[channel] == definitions[typeKey].color[channel],
                                    "type names use the exact color from the workshop registry")
                            end
                        end
                    end
                    check(found, "all five colored workshop names are visible")
                end
                local footerFound = false
                for _, fragment in ipairs(fragments()) do
                    if fragment.text:find("Change the workshop type", 1, true) then footerFound = true end
                    if footerFound then
                        for channel = 1, 4 do check(fragment.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel],
                            "all wrapped lines of the change-type note stay orange") end
                    end
                end
                check(footerFound, "type change explains the hours button, busy orders and mobile-site restriction")
            end
        end
    end
    badges = {}
    workshop:setWorkshopTypePlate(workshop.workshopType)
    workshop:updateConsumableTooltip(16)
    check(not workshop.fluidConditionTooltipBox.visible, "updated live details invalidate the visible popup")
    workshop:updateConsumableTooltip(500)
    check(workshop.fluidConditionTooltipBox.visible and not readTypeHelp():find("Current service details", 1, true),
        "type help still opens with no badges and clears old live details")
    local row = workshop.workshopTypeTooltipCell.adsFluidTooltipRow
    workshop:setWorkshopTypePlate(workshop.workshopType)
    workshop:updateConsumableTooltip(16)
    check(workshop.fluidConditionTooltipBox.visible and workshop.workshopTypeTooltipCell.adsFluidTooltipRow == row,
        "unchanged header refreshes do not reset the popup")
    local hiddenParent = element(0.9, 0.1)
    hiddenParent.visible = false
    for _, target in ipairs({workshop.workshopTypeIcon, workshop.workshopTypeOverline,
        workshop.workshopTypeText, workshop.workshopTypeEditButton}) do target.parent = hiddenParent end
    workshop:updateConsumableTooltip(16)
    check(not workshop.fluidConditionTooltipBox.visible, "hidden type plate cannot retain a tooltip through visible children")
    hiddenParent.visible = true
    workshop:updateConsumableTooltip(16)
    workshop:updateConsumableTooltip(500)
    check(workshop.fluidConditionTooltipBox.visible, "visible type plate recovers its help")
    g_lastMousePosX, g_lastMousePosY = 0.99, 0.9
    workshop:updateConsumableTooltip(16)
    check(not workshop.fluidConditionTooltipBox.visible, "leaving the type plate hides its help")
    g_gui.currentListener.target = {}
    workshop:updateConsumableTooltip(16)
    check(not workshop.fluidConditionTooltipBox.visible, "another dialog suppresses type help")
    g_gui.currentListener.target = workshop
    showCursor = false
    workshop:updateConsumableTooltip(500)
    check(not workshop.fluidConditionTooltipBox.visible, "hidden cursor suppresses type help")
    showCursor = true
    -- The entire executor row, including label, option text and arrows,
    -- is a single hover target. It never changes the selected work itself.
    workshop.managementOnly = false
    workshop.executorControls = element(0.91, 0.08)
    workshop.executorControls.absPosition[2], workshop.executorControls.absSize[2] = 0.32, 0.04
    local selection = workshop.orderSelection
    for _, page in ipairs({"maintenance", "repair", "overview", "additionalWorks"}) do
        workshop.activePage = page
        ADS_ConsumableTooltip.hide(workshop)
        g_lastMousePosX, g_lastMousePosY = 0.915, 0.33
        workshop:updateConsumableTooltip(16)
        workshop:updateConsumableTooltip(499)
        check(not workshop.fluidConditionTooltipBox.visible, "executor explanation uses the normal hover delay")
        workshop:updateConsumableTooltip(1)
        check(workshop.fluidConditionTooltipBox.visible, "executor block opens the shared framed popup")
        local text = readTypeHelp()
        check(workshop.fluidConditionTooltipTitle.text == localized.ads_ws_executor,
            "executor help uses the parameter name as its title")
        check(text:find("impact wrench", 1, true) and not text:find("toolbox", 1, true)
            and text:find("qualifications", 1, true),
            "executor help explains personal work and staff requirements")
        check(text:find("clears the current work list", 1, true) and text:find("once the order has started", 1, true),
            "executor help warns about clearing the cart and the running-order restriction")
        for _, option in ipairs({"me", "staff"}) do
            local label = localized["ads_ws_executor_" .. option] .. ":"
            local found = false
            for _, fragment in ipairs(fragments()) do
                check(not fragment.text:find("[h]", 1, true) and not fragment.text:find("[/h]", 1, true),
                    "executor heading markup never reaches the GUI")
                if fragment.text == label then
                    found = true
                    for channel = 1, 4 do
                        check(fragment.textColor[channel] == workshop.fluidConditionTooltipTitle.textColor[channel],
                            "executor option headings match the green popup title")
                    end
                end
            end
            check(found, "both executor options have distinct inline headings")
        end
        local footerFound = false
        for _, fragment in ipairs(fragments()) do
            if fragment.text:find("Choose the executor", 1, true) then footerFound = true end
            if footerFound then
                for channel = 1, 4 do check(fragment.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel],
                    "every wrapped line of the executor-switch warning is orange") end
            end
        end
        check(footerFound, "executor warning is present")
        for _, x in ipairs({0.95, 0.985}) do
            g_lastMousePosX = x
            workshop:updateConsumableTooltip(16)
            check(workshop.fluidConditionTooltipBox.visible and readTypeHelp() == text,
                "moving between the label, selection and arrows keeps one tooltip")
        end
        check(workshop.orderSelection == selection, "reading executor help does not clear the cart")
        workshop.executorControls.visible = false
        workshop:updateConsumableTooltip(16)
        check(not workshop.fluidConditionTooltipBox.visible, "hidden executor controls never retain a tooltip")
        workshop.executorControls.visible = true
    end
    g_gui.currentListener.target = {}
    workshop:updateConsumableTooltip(500)
    check(not workshop.fluidConditionTooltipBox.visible, "a modal dialog suppresses executor help")
    g_gui.currentListener.target = workshop
    showCursor = false
    workshop:updateConsumableTooltip(500)
    check(not workshop.fluidConditionTooltipBox.visible, "hidden cursor suppresses executor help")
    showCursor = true
    g_i18n.getText = originalGetText
end

-- The inspection dialog is reused across vehicles. Its compact widths,
-- stacked rows and visibility must reset when a tractor is opened next.
do
    local compact = setmetatable({vehicle = {}, isImplement = true}, {__index = ADS_InspectionDialog})
    for id in pairs(xmlIds) do
        compact[id] = element(710 / 1920, 1440 / 1920)
        compact[id].invalidateLayout = function() end
    end
    compact.inspectionRightPanel.size = {690 / 1920, 278 / 1080}
    compact.inspectionRightPanel.position[2] = 102 / 1080
    compact.inspectionLowerLayout.size[2] = 580 / 1080
    compact.dialogElement.size[2] = 900 / 1080
    compact.lubricationList.size[1] = 666 / 1920
    compact.technicalFluidsList.size[1] = 1366 / 1920
    compact.technicalFluidsList.listItemSpacing = 0
    compact.technicalFluidsList.cellDatabase = {technicalFluidsRowTemplate = element(0, 0)}
    compact.findingsList.size[1] = 1366 / 1920
    compact.findingsRowElement.position[2] = 10 / 1080
    compact.inspectionSummaryFindings.setDisabled = function(self, disabled) self.disabled = disabled end
    compact.visualFindingsSectionElement.size[2] = 92 / 1080

    local joint = "implementJointLubrication"
    local bearing = "implementBearingLubrication"
    local points = {[joint] = {}, [bearing] = {}}
    ADS_ServicePoints = {LUBRICATION_POINT_KEYS = {joint, bearing}}
    ADS_ServicePoints.getLubricationPointOffset = function(_, key) return points[key] end
    ADS_ServicePoints.getLubricationCondition = function(level)
        check(level == 1, "prototype reports full grease")
        return "ads_inspection_status_lubricated"
    end
    ADS_ServicePoints.getVisualFindings = function()
        return {{componentId = "plowShares", textKey = "ads_inspection_finding_plow_shares_chipped"}}
    end
    ADS_Consumables.getLubricationPointsName = function(keys) return keys[1] end
    ADS_Consumables.getLubricationLevel = function() return 1 end

    compact:updateImplementRows()
    compact.headerOwner = compact.vehicle
    check(compact:updateModeLayout(), "a detached header without fluids or filters requests compact templates")
    do
        local oldConsumables, oldUtils = ADS_Consumables, ADS_Utils
        local fitted = {}
        ADS_Consumables = setmetatable({
            isConsumableApplicable = function(_, key) return fitted[key] == true end,
            getFluidRoomLiters = function() return 0, 6, 1 end,
            getStateTier = function(state) return state and state.tier end,
            getVisualConditionKey = function() return "ads_inspection_status_requires_disassembly" end
        }, {__index = oldConsumables})
        ADS_Utils = setmetatable({
            getConsumableSizeBadge = function() return nil end,
            formatConsumableReplacementHours = function() return "1.0 h" end
        }, {__index = oldUtils})
        ADS_ServicePoints.HEADER_FLUID_KEYS = {"gearOil", "hydraulicOil"}
        ADS_ServicePoints.getVisualFluidReading = function() return "ads_inspection_status_serviceable" end
        compact.vehicle.spec_AdvancedDamageSystemImplement = {consumables = {}}
        for _, count in ipairs({1, 2, 0}) do
            fitted.gearOil, fitted.hydraulicOil, fitted.hydraulicOilFilter = count > 0, count == 2, count == 2
            compact:updateImplementRows()
            compact:appendHeaderRows(compact.vehicle)
            check(not compact:updateModeLayout() and compact.layoutIsImplement, "all detached headers stay compact")
            compact:updateLubricationLayout()
            compact:updateFindingsLayout()
            check(compact.inspectionFluidsPanel.visible == (count > 0) and not compact.inspectionLeftPanel.visible,
                "only fitted gauges need a separate panel")
            check(#compact.technicalFluidsData == count and #compact.filtersData == 0, "no duplicate consumables")
            if count > 0 then
                compact:updateFluidCardLayout()
                check(math.abs(compact.fluidCardWidth * count - 1035) < 0.001, "gauges fill the compact panel")
                check(compact.inspectionFluidsPanel.position[2] > compact.inspectionRightPanel.size[2]
                    and compact.visualFindingsSectionElement.position[2] > compact.inspectionFluidsPanel.position[2] + 120 / 1080,
                    "gauges sit between service rows and findings")
            end
            if count == 2 then
                check(compact.lubricationData[1].consumableKey == "hydraulicOilFilter"
                    and compact.lubricationData[1].conditionStatusKey == "ads_inspection_status_requires_disassembly"
                    and compact.lubricationData[2].consumableKey == joint, "filter precedes grease without revealing condition")
                local template = compact:getCellTypeForItemInSection(compact.lubricationList, 1, 1)
                local block = assert(xml:match('name="' .. template .. '".-</ListItem>'))
                local attrs = {}
                for name in block:gmatch('name="([^"]+)"') do attrs[name] = element(0, 0) end
                local cell = {getAttribute = function(_, name) return attrs[name] end}
                compact:populateCellForItemInSection(compact.lubricationList, 1, 1, cell)
                check(attrs.inspectionRemoveAction.adsVehicle == compact.vehicle
                    and attrs.inspectionHoursAction.adsConsumableKey == "hydraulicOilFilter",
                    "shared service list retains filter controls for the correct owner")
            end
        end
        ADS_Consumables, ADS_Utils = oldConsumables, oldUtils
    end
    compact.headerOwner = nil
    check(not compact:updateModeLayout(), "same mode keeps its row templates")
    compact:updateLubricationLayout()
    compact:updateFindingsLayout()
    check(compact.dialogElement.size[1] == 1085 / 1920, "window ends at the original hydraulics column")
    check(math.abs(compact.dialogElement.size[2] - 547 / 1080) < 0.0001, "compact window follows the lower shared header")
    check(compact.inspectionRightPanel.position[1] == 10 / 1920, "grease panel aligns with findings")
    ADS_VehicleSummaryTooltip = ADS_VehicleSummaryTooltip or {}
    ADS_VehicleSummaryTooltip.getStatusPlateColor = function(accent) return accent end
    compact:updateInspectionSummary()
    check(compact.inspectionSummary.visible and compact.inspectionSummary.size[1] == 1035 / 1920
        and compact.inspectionSummaryPlate.size[1] == compact.inspectionSummary.size[1], "summary fits the narrow dialog")
    local toggle = compact.inspectionSummaryFindings
    check(math.abs(toggle.position[1] + toggle.size[1] - 1015 / 1920) < 1e-6 and not toggle.disabled,
        "findings counter stays at the compact right margin")
    check(compact.summaryLevel == "warn" and compact.inspectionSummaryDetail.text == compact.findingsData[1].text,
        "visible implement symptom is reflected in the assessment")
    check(compact.inspectionRightPanel.size[2] == 177 / 1080
        and compact.visualFindingsSectionElement.position[2] == 185 / 1080
        and compact.inspectionSummary.position[2] == 222 / 1080, "findings sit between summary and service points")
    for _, list in ipairs({compact.lubricationList, compact.findingsList}) do
        local template = compact:getCellTypeForItemInSection(list)
        local height = list == compact.findingsList and 29 or 37
        check(xml:find('name="' .. template .. '" size="1011px ' .. height .. 'px"', 1, true)
            and list.size[1] == 1011 / 1920, "compact list uses cells matching its current width")
        list.reloadData = function() end
    end
    compact.hideFluidConditionTooltip = function() end
    compact:onClickFindings()
    check(not compact.visualFindingsSectionElement.visible and compact.inspectionRightPanel.size[2] == 214 / 1080,
        "collapsing findings releases space to service points")
    for i = 2, 4 do compact.findingsData[i] = {hasSuspiciousSymptoms = true} end
    compact:onClickFindings()
    check(compact.findingsSliderBox.visible and compact.findingsList.size[2] == 97 / 1080
        and compact.findingsSliderBox.position[1] == 991 / 1920, "compact report scrolls after three findings")
    for i = 4, 2, -1 do compact.findingsData[i] = nil end
    compact:updateFindingsLayout()
    check(not compact.inspectionFluidsPanel.visible and not compact.coolingAndAirSectionElement.visible
        and not compact.vehicleSummarySpecs.visible, "compact dialog hides engine service panels and hydraulic specs")
    check(not compact.summaryServiceRow.visible and compact.summaryHoursRow.position[1] == 746 / 1920
        and compact.summaryValueRow.position[1] == 896 / 1920, "three header figures fit the narrow dialog")
    compact.vehicle.spec_AdvancedDamageSystemImplement = {reliability = 1, maintainability = 1.15}
    dofile("scripts/ADS_Utils.lua")
    AdvancedDamageSystem = {STATES = {EXCELLENT = "ads_spec_state_excellent"}}
    EconomyManager = {DIRECT_SELL_MULTIPLIER = 1}
    g_currentMission, g_storeManager = nil, nil
    g_i18n.formatMoney = function(_, value) return tostring(value) end
    ADS_Components.getConditionLevel = function() return 1 end
    ADS_Workshop.getRevision = function() return 0 end
    ADS_Maintenance.getLastInspectionDate = function() return nil end
    local savedTooltip, savedWarranty, savedLeasing = ADS_VehicleSummaryTooltip, ADS_Warranty, ADS_Leasing
    dofile("gui/elements/ADS_VehicleSummaryTooltip.lua")
    ADS_Warranty = {getFactoryWarrantyRemaining = function() return nil end}
    ADS_Leasing = {isLeasedVehicle = function() return false end}
    compact:updateVehicleSummary()
    check(compact.conditionValueElement.text == g_i18n:getText("ads_spec_state_excellent"),
        "compact header reads condition from the implement")
    check(compact.serviceIntervalValueElement.text == g_i18n:getText("ads_inspection_not_applicable"),
        "implements have no service counter")

    local target = compact.vehicle
    target.operatingTime = 9000000
    target.getCurrentStatus = function() return "ready" end
    target.getImageFilename = function() return "" end
    target.getFullName = function() return "Test plow" end
    target.getLastInspectedCondition = function() return nil end
    ADS_Workshop.getContext = function() return {} end
    ADS_Workshop.getContextSignature = function() return "" end
    ADS_Workshop.getQuoteEpoch = function() return 0 end
    ADS_Maintenance.getVehicleSpec = function(vehicle) return vehicle.spec_AdvancedDamageSystemImplement end
    local header = setmetatable({vehicle = target, updateBalance = function() end,
        updateServiceProgressText = function(self) self.headerComplete = true end}, {__index = ADS_WorkshopDialog})
    for _, name in ipairs({"vehicleInfoContainer", "managementInfoContainer",
        "vehicleButton", "actionButtonBox", "vehicleImage", "vehicleNameValue", "operatingHoursValue",
        "vehicleAgeElement", "vehicleValueElement", "vehicleNewPriceElement", "conditionValueElement",
        "conditionNoteElement", "conditionSegment1", "conditionSegment2", "conditionSegment3", "conditionSegment4",
        "conditionSegment5", "summaryConditionRow", "summaryServiceRow", "summaryHoursRow", "summaryValueRow",
        "serviceIntervalValueElement", "serviceIntervalNoteElement", "serviceIntervalBar", "serviceIntervalBarFill", "summaryWarrantyCard", "summaryWarrantyBorder", "summaryWarrantySurface",
        "summaryWarrantyIcon", "summaryWarrantyTitle", "summaryWarrantyText", "summaryWarrantyBar", "summaryLeasingCard"}) do
        header[name] = element(0, 0)
    end
    header.actionButtonBox.invalidateLayout = function() end
    header.vehicleImage.setImageFilename = function() end
    header:updateScreen()
    check(header.headerComplete and header.operatingHoursValue.text == "2.5 " .. g_i18n:getText("ads_ws_hours_unit"),
        "workshop opens for an implement without the Enterable formatter and uses its operating hours")
    ADS_VehicleSummaryTooltip, ADS_Warranty, ADS_Leasing = savedTooltip, savedWarranty, savedLeasing
    header.overviewNavButton, header.maintenanceNavButton, header.repairNavButton = element(0, 0), element(0, 0), element(0, 0)
    header.additionalWorksNavButton = element(0, 0)
    header.additionalWorkSections, header.activePage = {{id = "staleMotorizedTuning"}}, "additionalWorks"
    header.setActivePage = function(self, page) self.activePage = page end
    header:updateNavigationAvailability()
    check(not header.additionalWorksNavButton.visible and header.activePage == "overview",
        "implement workshop hides tuning and leaves a previously active tuning page")
    check(ADS_Utils.formatVehicleOperatingHours({getFormattedOperatingTime = function() return 3.2 end}) == 3.2,
        "workshop retains the native formatter when available")
    check(#compact.lubricationData == 2, "both detected grease points are listed")
    check(compact.lubricationData[1].consumableKey == joint and ADS_ConsumableTooltip.isConsumable(joint),
        "joint lubrication row exposes tooltip consumable key")
    check(compact.lubricationData[2].consumableKey == bearing and ADS_ConsumableTooltip.isConsumable(bearing),
        "bearing lubrication row exposes tooltip consumable key")
    check(compact.findingsData[1].isImplement and compact.findingsData[1].text == "ads_inspection_finding_plow_shares_chipped",
        "implement report presents the same visible symptom as the manual point")

    -- Step 11: implement lubrication row template badges, getInspectionPointDetails support, and dialog tooltips.
    local implTemplateBlock = xml:match('name="implementLubricationRowTemplate".-</ListItem>') or ""
    check(implTemplateBlock:find('name="tierBadge"', 1, true) ~= nil
        and implTemplateBlock:find('name="tierBadgeText"', 1, true) ~= nil,
        "implementLubricationRowTemplate declares tierBadge and tierBadgeText")

    local savedGetStateTier = ADS_Consumables.getStateTier
    local savedGetTierBadge = ADS_Utils.getTierBadge
    ADS_Consumables.getStateTier = function(st) return st and st.tier end
    ADS_Utils.getTierBadge = function(_, tier, _)
        if tier == nil then return nil end
        return { text = tostring(tier), color = {0.2, 0.4, 0.8, 1}, textColor = {1, 1, 1, 1} }
    end
    local implForDetails = {
        spec_AdvancedDamageSystemImplement = {
            consumables = {
                [joint] = { level = 0.9, tier = "ORIGINAL" },
                [bearing] = { level = 0.8, tier = "PREMIUM" }
            }
        }
    }
    local jointDetails = ADS_InspectionDialog.getInspectionPointDetails(implForDetails, joint)
    local bearingDetails = ADS_InspectionDialog.getInspectionPointDetails(implForDetails, bearing)
    check(jointDetails ~= nil and jointDetails.badges[1] ~= nil and jointDetails.badges[1].text == "ORIGINAL",
        "getInspectionPointDetails returns ORIGINAL tier badge for implement joint lubrication")
    check(bearingDetails ~= nil and bearingDetails.badges[1] ~= nil and bearingDetails.badges[1].text == "PREMIUM",
        "getInspectionPointDetails returns PREMIUM tier badge for implement bearing lubrication")

    -- Re-run updateImplementRows with tier data and verify badge layout on wider implement row.
    compact.vehicle = implForDetails
    compact.vehicle.spec_AdvancedDamageSystemImplement.reliability = 1
    compact.vehicle.spec_AdvancedDamageSystemImplement.maintainability = 1.15
    compact:updateImplementRows()
    local implRowCell = {
        attrs = {
            inspectionIcon = element(0, 0),
            inspectionTitle = element(55 / 1920, 0),
            tierBadge = element(55 / 1920, 0),
            tierBadgeText = element(55 / 1920, 0),
            inspectionCondition = element(495 / 1920, 0)
        },
        getAttribute = function(self, name) return self.attrs[name] end
    }
    implRowCell.attrs.inspectionTitle.size = {420 / 1920, 37 / 1080}
    implRowCell.attrs.tierBadge.setColor = function() end
    compact:populateCellForItemInSection(compact.lubricationList, 1, 1, implRowCell)
    check(implRowCell.attrs.tierBadge.visible and implRowCell.attrs.tierBadgeText.text == "ORIGINAL",
        "implement lubrication row renders grease tierBadge")
    check(implRowCell.attrs.inspectionTitle.size[1] > (270 - 55) / 1920,
        "implement lubrication row preserves wider implement title column")
    check(implRowCell.attrs.tierBadge.position[1] + implRowCell.attrs.tierBadge.size[1] <= 485 / 1920 + 0.0001,
        "implement lubrication tierBadge stays before condition column at 495px")

    local summaryUpdated, fluidTooltipUpdated, dateUpdated = 0, 0, 0
    local savedSummaryTooltip = ADS_VehicleSummaryTooltip
    local savedSuperClass = ADS_InspectionDialog.superClass
    ADS_InspectionDialog.superClass = function()
        return { update = function() end }
    end
    ADS_VehicleSummaryTooltip = {
        update = function() summaryUpdated = summaryUpdated + 1 end,
        hide = function() end
    }
    compact.updateFluidConditionTooltip = function() fluidTooltipUpdated = fluidTooltipUpdated + 1 end
    compact.updateInspectionDate = function(self)
        dateUpdated = dateUpdated + 1
        self.inspectionStateRevision = ADS_Workshop.getRevision()
    end
    compact.inspectionStateRevision = -1
    compact:update(16)
    check(dateUpdated == 1, "implement inspection dialog still refreshes confirmed inspection date")
    check(summaryUpdated == 1 and fluidTooltipUpdated == 1,
        "implement inspection dialog updates summary and consumable tooltips in update(dt)")

    ADS_InspectionDialog.superClass = savedSuperClass
    ADS_VehicleSummaryTooltip = savedSummaryTooltip
    ADS_Consumables.getStateTier = savedGetStateTier
    ADS_Utils.getTierBadge = savedGetTierBadge

    points = {}
    compact:updateImplementRows()
    compact:updateLubricationLayout()
    check(#compact.lubricationData == 0 and not compact.lubricationList.visible and compact.lubricationEmpty.visible,
        "an implement without points shows a centered empty state")
    compact.isImplement = false
    compact.findingsData = {}
    compact:updateModeLayout()
    compact:updateFindingsLayout()
    check(compact.dialogElement.size[1] == 1440 / 1920 and math.abs(compact.dialogElement.size[2] - 795 / 1080) < 1e-6,
        "motorized dialog returns to the original dimensions")
    check(compact.technicalFluidsList.size[1] == 1366 / 1920
        and compact.lubricationList.size[1] == 666 / 1920 and compact.findingsList.size[1] == 1366 / 1920,
        "motorized list widths are restored")
    local expectedMotorizedTemplates = {
        {compact.technicalFluidsList, "technicalFluidsRowTemplate"},
        {compact.filtersList, "filtersRowTemplate"},
        {compact.coolingAndAirList, "coolingAndAirRowTemplate"},
        {compact.lubricationList, "lubricationRowTemplate"},
        {compact.findingsList, "findingsRowTemplate"}
    }
    for _, entry in ipairs(expectedMotorizedTemplates) do
        local template = compact:getCellTypeForItemInSection(entry[1])
        check(template == entry[2] and xml:find('name="' .. template .. '"', 1, true) ~= nil,
            "motorized list returns its own XML template: " .. tostring(entry[2]))
    end
    check(compact.findingsRowElement.position[2] == 0 and xml:find('name="findingsRowTemplate" size="1366px 29px"', 1, true), "motorized findings fill one row")
    check(compact.inspectionFluidsPanel.visible,
        "motorized information is visible after switching back")
end

;(function()
    dofile("scripts/core/ADS_ImplementState.lua")
    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    local tractorKey, loaderKey = "loaderLubrication", "implementJointLubrication"
    local function makeLoader(name, level, tier)
        return {
            getFullName = function() return name end,
            spec_AdvancedDamageSystemImplement = {
                implementCapabilities = {isTractorFrontLoader = true},
                consumables = {[loaderKey] = {level = level, tier = tier}}
            }
        }
    end
    local mx = makeLoader("MX U410", 0.1, "ORIGINAL")
    local quicke = makeLoader("Quicke Q4M with a long custom model name", 0.5, "PREMIUM")
    local attached = {object = mx, jointDescIndex = 1}
    local tractor = {
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = {loaderEquipmentLubricationEnabled = true, hitchLubricationEnabled = true},
            consumables = {[tractorKey] = {level = 1, tier = "LIZARD"}, hitchLubrication = {level = 0.5}}
        },
        spec_attacherJoints = {attacherJoints = {{jointType = 5}}, attachedImplements = {attached}}
    }
    ADS_Consumables.isConsumableApplicable = function(vehicle, key)
        local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
        return spec.consumables[key] ~= nil
    end
    ADS_Consumables.LUBRICATION_KEYS = {[tractorKey] = true, [loaderKey] = true}
    ADS_Consumables.getStateTier = function(state) return state ~= nil and state.tier or nil end
    ADS_Consumables.getFluidRoomLiters = function() return 0, 0, 1 end
    ADS_Consumables.getVisualConditionKey = function() return "ads_inspection_status_serviceable" end
    ADS_ServicePoints.getCloggingCondition = function() return "ads_inspection_status_clean" end
    ADS_ServicePoints.getVisualFluidReading = function() return "ads_inspection_status_serviceable" end
    ADS_ServicePoints.getLubricationCondition = function(level)
        if level < 0.25 then return "ads_inspection_status_lubrication_required" end
        if level < 0.75 then return "ads_inspection_status_lubricant_low" end
        return "ads_inspection_status_lubricated"
    end

    local screen = setmetatable({vehicle = tractor, isImplement = false}, {__index = ADS_InspectionDialog})
    for id in pairs(xmlIds) do screen[id] = element(0, 0) end
    screen.dialogElement.size[2] = 900 / 1080
    screen.inspectionRightPanel.size[2] = 278 / 1080
    screen:updateMotorizedRows()
    screen:updateLubricationLayout()
    screen:updateFindingsLayout()
    local rows = screen.lubricationData
    check(#rows == 3 and rows[1].consumableKey == tractorKey and rows[2].consumableKey == "hitchLubrication"
        and rows[3].consumableKey == loaderKey, "native, hitch and attached loader grease have distinct rows")
    check(math.abs(screen.lubricationList.size[2] - 314 / 1080) < 0.00001
        and math.abs(screen.lubricationList.position[2] - 10 / 1080) < 0.00001,
        "the grease list reserves room for seven points")
    check(screen.lubricationList.position[1] == 12 / 1920 and screen.inspectionRightPanel.position[1] == 710 / 1920
        and screen.coolingAndAirList.position[2] == 0.2, "grease and cooling have independent panels")
    check(rows[1].sizeBadge == nil and rows[3].sizeBadge.text == "MX U410",
        "only the attached loader row has its model badge")
    check(rows[1].greaseOwner == nil and rows[2].greaseOwner == nil and rows[3].greaseOwner == mx,
        "only the mounted loader row listens to grease updates from that loader")
    check(rows[1].conditionStatusKey == "ads_inspection_status_lubricated"
        and rows[3].conditionStatusKey == "ads_inspection_status_lubrication_required"
        and rows[3].tierBadge.color == ADS_Utils.TIER_BADGES.grease.ORIGINAL.color,
        "attached row reads the attachment's own level and grease tier")

    local rowTemplate = assert(xml:match('name="lubricationRowTemplate".-</ListItem>'))
    local attrs = {}
    for _, name in ipairs({"inspectionTitle", "inspectionCondition", "inspectionIcon",
        "sizeBadge", "sizeBadgeText", "tierBadge", "tierBadgeText"}) do
        check(rowTemplate:find('name="' .. name .. '"', 1, true) ~= nil, "lubrication template provides " .. name)
        attrs[name] = element(55 / 1920, 215 / 1920)
    end
    local rowCell = {getAttribute = function(_, name) return attrs[name] end}
    -- Emulate scrolling text measured against the current (possibly recycled) box.
    attrs.sizeBadgeText:setSize(40 / 1920, nil)
    attrs.sizeBadgeText.getTextWidth = function(self)
        return math.min(#self.text * 6 / 1920, self.size[1])
    end
    screen:populateCellForItemInSection(screen.lubricationList, 1, 3, rowCell)
    check(attrs.sizeBadge.visible and attrs.sizeBadgeText.text == "MX U410" and attrs.tierBadge.visible,
        "the cell draws the model and grease badges")
    check(rowCell.adsFluidTooltipType == tractorKey and rows[3].iconKey == tractorKey,
        "the attached point uses the front-loader help and icon")

    local point = rows[3]
    local model, tier, title = point.sizeBadge.text, point.tierBadge, point.title
    point.sizeBadge.text = "CASE IH 3162 TerraFlex"
    for _, hasTier in ipairs({true, false}) do
        point.tierBadge = hasTier and {text = 'HEAVY-DUTY', color = tier.color} or nil
        point.title = hasTier and "Header joints" or "Bolted connections"
        screen:populateCellForItemInSection(screen.lubricationList, 1, 3, rowCell)
        local width = attrs.sizeBadge.size[1] * 1920
        check(width >= #point.sizeBadge.text * 6 + 8 and width <= #point.sizeBadge.text * 6 + 9
            and attrs.sizeBadgeText.size[1] == attrs.sizeBadge.size[1],
            ("header model width %s, expected %s, tier %s"):format(width, #point.sizeBadge.text * 6 + 8, tostring(hasTier)))
        check(attrs.tierBadge.visible == hasTier, "fasteners release the grease badge space")
    end
    point.sizeBadge.text, point.tierBadge, point.title = model, tier, title
    screen:populateCellForItemInSection(screen.lubricationList, 1, 3, rowCell)
    check(attrs.sizeBadge.size[1] * 1920 < 52, "short loader model shrinks the recycled badge")

    mx.spec_AdvancedDamageSystemImplement.consumables[loaderKey].level = 1
    screen:updateMotorizedRows()
    check(screen.lubricationData[3].conditionStatusKey == "ads_inspection_status_lubricated",
        "reopening the report after greasing shows the new reading")
    attached.object = quicke
    screen:updateMotorizedRows()
    screen:populateCellForItemInSection(screen.lubricationList, 1, 3, rowCell)
    check(attrs.sizeBadgeText.text == quicke:getFullName()
        and screen.lubricationData[3].conditionStatusKey == "ads_inspection_status_lubricant_low",
        "swapping loaders refreshes the model and reading")
    check(attrs.tierBadge.position[1] + attrs.tierBadge.size[1] <= 365 / 1920,
        "a long model badge does not push grease type into the condition column")
    attached.object = nil
    screen:updateMotorizedRows()
    screen:updateLubricationLayout()
    screen:updateFindingsLayout()
    screen:populateCellForItemInSection(screen.lubricationList, 1, 2, rowCell)
    check(#screen.lubricationData == 2 and screen.lubricationData[2].consumableKey == "hitchLubrication"
        and not attrs.sizeBadge.visible and not attrs.sizeBadgeText.visible,
        "detaching the loader leaves the hitch visible and clears the recycled model badge")
    tractor.spec_AdvancedDamageSystem.consumables.ptoLubrication = {level = 0.1, tier = "PREMIUM"}
    screen:updateMotorizedRows()
    screen:populateCellForItemInSection(screen.lubricationList, 1, 3, rowCell)
    check(#screen.lubricationData == 3 and screen.lubricationData[3].consumableKey == "ptoLubrication"
        and screen.lubricationData[3].conditionStatusKey == "ads_inspection_status_lubrication_required"
        and screen.lubricationData[2].conditionStatusKey == "ads_inspection_status_lubricant_low",
        "PTO and rear hitch retain independent visual conditions")
    check(attrs.inspectionIcon.imageFilename == "images/icons/service/consumables/ptoLubrication.dds",
        "PTO grease row displays the dedicated lubrication icon")
    screen.lubricationData = {}
    screen:updateLubricationLayout()
    check(screen.lubricationEmpty.visible and screen.lubricationSectionElement.visible
        and screen.rightPanelBorder.visible and not screen.lubricationList.visible,
        "empty grease section retains its heading and frame")
    screen:updateFindingsLayout()
    check(not screen.visualFindingsSectionElement.visible and screen.inspectionFluidsPanel.position[2] == 342 / 1080,
        "an empty report leaves no blank findings strip")
    screen.findingsData = {}
    local previousHeight = screen.dialogElement.size[2]
    for i = 1, 3 do
        table.insert(screen.findingsData, {hasSuspiciousSymptoms = true})
        screen:updateLubricationLayout()
        screen:updateFindingsLayout()
        check(screen.findingsList.size[2] == (34 * i - 5) / 1080 and not screen.findingsSliderBox.visible
            and screen.dialogElement.size[2] > previousHeight, "one full-width row per finding until the third")
        previousHeight = screen.dialogElement.size[2]
    end
    screen.findingsData = {}
    for i = 1, 10 do
        table.insert(screen.lubricationData, {})
        table.insert(screen.findingsData, {hasSuspiciousSymptoms = true})
    end
    screen:updateLubricationLayout()
    screen:updateFindingsLayout()
    check(not screen.lubricationEmpty.visible and screen.lubricationList.visible, "adding grease points hides the empty hint")
    check(screen.filtersList.listItemSpacing == screen.lubricationList.listItemSpacing
        and 7 * 37 / 1080 + 6 * screen.lubricationList.listItemSpacing <= screen.lubricationList.size[2],
        "seven full rows fit with findings expanded and both columns stay aligned")
    check(screen.lubricationList.size[2] == 278 / 1080 and screen.findingsList.size[2] == 97 / 1080
        and screen.findingsSliderBox.visible
        and screen.coolingAndAirList.position[2] == 0.2 and math.abs(screen.dialogElement.size[2] - 864 / 1080) < 1e-6,
        "overflow scrolls inside each section without changing the report height")
    screen.hideFluidConditionTooltip = function() end
    for _, list in ipairs({screen.filtersList, screen.lubricationList, screen.coolingAndAirList, screen.findingsList}) do
        list.reloadData = function() end
    end
    for _, expanded in ipairs({true, false, true}) do
        check(screen.visualFindingsSectionElement.visible == expanded
            and screen.inspectionFluidsPanel.position[2] == (expanded and 306 or 342) / 1080
            and screen.filtersList.size[2] == (expanded and 278 or 314) / 1080,
            "the findings toggle moves all service panels without accumulating offsets")
        screen:onClickFindings()
    end
end)()

-- Keep the report open across local service, replacement of streamed state and header swaps.
;(function()
    dofile("scripts/core/ADS_ServicePoints.lua")
    local drive, bearing, joint = "harvestDriveLubrication", "implementBearingLubrication", "implementJointLubrication"
    local function makeHeader(name, level)
        return {getFullName = function() return name end, spec_AdvancedDamageSystemImplement = {
            consumables = {[bearing] = {level = level, tier = "ORIGINAL"}, [joint] = {level = 1, tier = "PREMIUM"},
                implementFasteners = {level = 0.1}}}}
    end
    local header = makeHeader("FD250", 0.2)
    local motor = {[drive] = {level = 0.2, tier = "ORIGINAL"}}
    local combine = {spec_AdvancedDamageSystem = {adsVehicleCapabilities = {}, consumables = motor}}
    ADS_Headers = {getCombine = function() return nil end}
    ADS_Maintenance.getWorkshopHeader = function() return header end
    ADS_InspectionDialog.superClass = function() return {update = function() end} end
    ADS_VehicleSummaryTooltip = {update = function() end}
    ADS_Consumables.LUBRICATION_KEYS = {[drive] = true, [bearing] = true, [joint] = true}
    ADS_ServicePoints.LUBRICATION_POINT_KEYS = {bearing, joint}
    ADS_ServicePoints.HEADER_FLUID_KEYS = {}
    ADS_ServicePoints.getLubricationPointOffset = function() return {} end
    ADS_ServicePoints.getFastenersCondition = function() return "loose" end
    ADS_ServicePoints.getVisualFindings = function() return {} end
    local redraws, builds, summaries = 0, 0, 0
    local list = {viewOffset = 0.08, updateView = function(_, updateSlider, repopulate)
        check(not updateSlider and repopulate, "refresh visible grease cells without moving the slider")
        redraws = redraws + 1
    end}
    local screen = setmetatable({vehicle = combine, isImplement = false, lubricationList = list,
        updateInspectionSummary = function(_, readingsOnly)
            check(readingsOnly, "a live reading keeps the summary layout")
            summaries = summaries + 1
        end,
        updateFluidConditionTooltip = function() end}, {__index = ADS_InspectionDialog})
    function screen:updateScreen()
        builds = builds + 1
        self.headerOwner = header
        self:updateMotorizedRows()
        if header then self:appendHeaderRows(header) end
    end
    screen:updateScreen()
    local rows = screen.lubricationData
    local points = header.spec_AdvancedDamageSystemImplement.consumables
    screen:update(250)
    check(redraws == 0, "fresh header rows have the correct initial grease type")
    points[bearing].level = 1
    screen:update(249)
    check(redraws == 0, "use the existing report timer")
    screen:update(1)
    check(rows[2].conditionStatusKey == "ads_inspection_status_lubricated" and redraws == 1,
        "local header service updates the bearing without changing the drive")
    points[bearing].tier = "PREMIUM"
    screen:update(250)
    check(rows[2].tierBadge.color == ADS_Utils.TIER_BADGES.grease.PREMIUM.color and redraws == 2,
        "a grease type change alone updates the badge")
    header.spec_AdvancedDamageSystemImplement.consumables = makeHeader("FD250", 0.1).spec_AdvancedDamageSystemImplement.consumables
    motor[drive].level = 1
    screen:update(250)
    check(rows[1].conditionStatusKey == "ads_inspection_status_lubricated"
        and rows[2].conditionStatusKey == "ads_inspection_status_lubrication_required"
        and rows[2].tierBadge.color == ADS_Utils.TIER_BADGES.grease.ORIGINAL.color
        and rows[4].conditionStatusKey == "loose" and redraws == 3, "one redraw reads both owners after stream reset")
    motor[drive].level = 0.99
    for i = 1, 20 do screen:update(250) end
    check(redraws == 3 and builds == 1 and list.viewOffset == 0.08, "same status preserves the scrolled report")
    motor[drive] = nil
    header = makeHeader("375 Plus", 1)
    screen:update(250)
    check(builds == 2 and screen.lubricationData[1].owner == header, "header swap replaces the old owner")
    header.spec_AdvancedDamageSystemImplement.consumables[bearing].level = 0.1
    screen:update(250)
    check(redraws == 4 and screen.lubricationData[1].conditionStatusKey == "ads_inspection_status_lubrication_required",
        "header rows refresh even when no combine grease points are present")
    header = nil
    screen:update(250)
    check(builds == 3 and #screen.lubricationData == 0, "detachment drops the header rows")

    local detached = makeHeader("FD250", 1)
    screen.vehicle, screen.headerOwner, screen.isImplement = detached, detached, true
    screen.inspectionStateRevision = ADS_Workshop.getRevision()
    screen:updateImplementRows()
    screen:appendHeaderRows(detached)
    detached.spec_AdvancedDamageSystemImplement.consumables[bearing].level = 0.5
    screen:update(250)
    check(redraws == 5 and screen.lubricationData[1].conditionStatusKey == "ads_inspection_status_lubrication_required",
        "compact report reads the detached header at the exact service threshold")
    check(summaries == 5, "one summary refresh per batch of changed readings")
end)()

print("ADS_InspectionFluidTooltipTest: " .. checks .. " checks passed")
